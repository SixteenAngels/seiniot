// Experimental valid 1D convolution. Each INT8 occupies the low byte of a word.
// Host is locked out during DMA and convolution; memories are not reset.
module conv1d_top #(parameter AW=10, DEPTH=(1<<AW)) (
 input logic clk,rst,
 input logic host_req,host_we,
 input logic [AW-1:0] host_addr,
 input logic [31:0] host_wdata,
 output logic host_ready,host_valid,
 output logic [31:0] host_rdata,
 input logic dma_start,
 input logic [AW-1:0] dma_src,dma_dst,
 input logic [AW:0] dma_count,
 output logic dma_busy,dma_done,dma_error,
 input logic conv_start,
 input logic [AW-1:0] input_base,weight_base,output_base,
 input logic [AW:0] samples,taps,
 output logic conv_busy,conv_done,conv_error
);
 logic [31:0] mem [0:DEPTH-1];
 logic dreq,dwe,dready,dvalid;
 logic [AW-1:0] daddr;
 logic [31:0] dwdata,drdata;
 word_copy_dma #(.AW(AW),.WIDTH(32)) dma(
  .clk(clk),.rst(rst),.start(dma_start && !conv_busy && !conv_start),
  .src(dma_src),.dst(dma_dst),.count(dma_count),.busy(dma_busy),.done(dma_done),.error(dma_error),
  .req(dreq),.we(dwe),.addr(daddr),.wdata(dwdata),.ready(dready),.valid(dvalid),.rdata(drdata));
 typedef enum logic [2:0] {IDLE,READ_X,READ_W,MAC,WRITE_Y} state_t;
 state_t state;
 logic [AW-1:0] ib,wb,ob;
 logic [AW:0] n,k,out_idx,tap_idx;
 logic signed [7:0] xv,wv;
 logic signed [31:0] acc;
 logic [AW+1:0] in_end,weight_end,out_end,out_count;
 logic invalid;
 always_comb begin
  conv_busy=(state!=IDLE);
  out_count={1'b0,samples}-{1'b0,taps}+1'b1;
  in_end={2'b0,input_base}+{1'b0,samples};
  weight_end={2'b0,weight_base}+{1'b0,taps};
  out_end={2'b0,output_base}+out_count;
  invalid=(samples==0 || taps==0 || taps>samples ||
    in_end>DEPTH || weight_end>DEPTH || out_end>DEPTH ||
    ({2'b0,output_base}<in_end && {2'b0,input_base}<out_end) ||
    ({2'b0,output_base}<weight_end && {2'b0,weight_base}<out_end));
  host_ready=host_req && !rst && !dma_busy && !conv_busy && !dma_start && !conv_start && host_addr<DEPTH;
  dready=dreq && !rst && !conv_busy && daddr<DEPTH;
 end
 always_ff @(posedge clk) begin
  if(rst) begin
   state<=IDLE; conv_done<=0;conv_error<=0; host_valid<=0;host_rdata<=0;
   dvalid<=0;drdata<=0; ib<=0;wb<=0;ob<=0;n<=0;k<=0;out_idx<=0;tap_idx<=0; xv<=0;wv<=0;acc<=0;
  end else begin
   conv_done<=0;host_valid<=0;dvalid<=0;
   if(host_ready) begin
    if(host_we) mem[host_addr]<=host_wdata;
    else begin host_rdata<=mem[host_addr];host_valid<=1;end
   end
   if(dready) begin
    if(dwe) mem[daddr]<=dwdata;
    else begin drdata<=mem[daddr]; dvalid<=1; end
   end
   case(state)
    IDLE: if(conv_start && !dma_busy && !dma_start) begin
     conv_error<=invalid;
     if(invalid) conv_done<=1;
     else begin ib<=input_base;wb<=weight_base;ob<=output_base;n<=samples;k<=taps;out_idx<=0;tap_idx<=0;acc<=0;state<=READ_X;end
    end
    READ_X: begin xv<=mem[ib+out_idx+tap_idx][7:0];state<=READ_W;end
    READ_W: begin wv<=mem[wb+tap_idx][7:0];state<=MAC;end
    MAC: begin
     acc<=acc+$signed(xv)*$signed(wv);
     if(tap_idx+1==k) state<=WRITE_Y;
     else begin tap_idx<=tap_idx+1'b1;state<=READ_X;end
    end
    WRITE_Y: begin
     mem[ob+out_idx]<=acc;
     if(out_idx==n-k) begin state<=IDLE;conv_done<=1;end
     else begin out_idx<=out_idx+1'b1;tap_idx<=0;acc<=0;state<=READ_X;end
    end
    default: state<=IDLE;
   endcase
  end
 end
endmodule
