// Experimental single-channel valid 1D cross-correlation; one INT8 per word.
module banked_conv1d #(parameter BANKS=4, DEPTH=256, AW=$clog2(BANKS*DEPTH), LANES=8)(
 input logic clk,rst,
 input logic host_req,host_we,input logic [AW-1:0] host_addr,input logic [31:0] host_wdata,
 output logic host_ready,host_valid,output logic [31:0] host_rdata,
 input logic dma_start,input logic [AW-1:0] dma_src,dma_dst,input logic [AW:0] dma_count,
 output logic dma_busy,dma_done,dma_error,
 input logic start,input logic [AW-1:0] input_base,weight_base,output_base,
 input logic [AW:0] samples,taps,input logic signed [31:0] multiplier,input logic [5:0] shift,input logic signed [7:0] zero_point,input logic relu,
 output logic busy,done,error
);
 typedef enum logic [2:0] {IDLE,ISSUE,WAIT_NPU,WRITE_RESULT} state_t;
 state_t state;
 logic [AW-1:0] ib,wb,ob;logic [AW:0] n,k,index;
 logic signed [31:0] mult;logic [5:0] sh;logic signed [7:0] zp;logic activation;
 logic [AW+1:0] in_end,weight_end,out_end,out_count;
 logic invalid,npu_busy,npu_done,npu_error;logic signed [7:0] npu_result,held_result;
 logic sub_req,sub_we,sub_ready,sub_valid;logic [AW-1:0] sub_addr;logic [31:0] sub_wdata,sub_rdata;
 always_comb begin
  busy=state!=IDLE;
  out_count={1'b0,samples}-{1'b0,taps}+1'b1;
  in_end={2'b0,input_base}+{1'b0,samples};weight_end={2'b0,weight_base}+{1'b0,taps};out_end={2'b0,output_base}+out_count;
  invalid=(samples==0 || taps==0 || taps>samples || in_end>BANKS*DEPTH || weight_end>BANKS*DEPTH || out_end>BANKS*DEPTH ||
   ({2'b0,output_base}<in_end && {2'b0,input_base}<out_end) || ({2'b0,output_base}<weight_end && {2'b0,weight_base}<out_end));
  sub_req=(state==WRITE_RESULT) || (!busy && !start && host_req);
  sub_we=(state==WRITE_RESULT) || host_we;
  sub_addr=(state==WRITE_RESULT)?ob+index:host_addr;
  sub_wdata=(state==WRITE_RESULT)?{{24{held_result[7]}},held_result}:host_wdata;
  host_ready=!busy && !start && sub_ready;
  host_valid=!busy && !start && sub_valid;
  host_rdata=sub_rdata;
 end
 banked_dot_subsystem #(.BANKS(BANKS),.DEPTH(DEPTH),.AW(AW),.LANES(LANES)) engine(
  .clk(clk),.rst(rst),.host_req(sub_req),.host_we(sub_we),.host_addr(sub_addr),.host_wdata(sub_wdata),.host_ready(sub_ready),.host_valid(sub_valid),.host_rdata(sub_rdata),
  .dma_start(dma_start && !busy && !start),.dma_src(dma_src),.dma_dst(dma_dst),.dma_count(dma_count),.dma_busy(dma_busy),.dma_done(dma_done),.dma_error(dma_error),
  .npu_start(state==ISSUE),.x_base(ib+index),.w_base(wb),.length(k),.multiplier(mult),.shift(sh),.zero_point(zp),.relu(activation),
  .npu_busy(npu_busy),.npu_done(npu_done),.npu_error(npu_error),.npu_result(npu_result));
 always_ff @(posedge clk) begin
  if(rst) begin state<=IDLE;done<=0;error<=0;ib<=0;wb<=0;ob<=0;n<=0;k<=0;index<=0;mult<=0;sh<=0;zp<=0;activation<=0;held_result<=0;end
  else begin
   done<=0;
   case(state)
    IDLE: if(start && !dma_busy && !dma_start) begin
     error<=invalid;
     if(invalid) done<=1;
     else begin ib<=input_base;wb<=weight_base;ob<=output_base;n<=samples;k<=taps;index<=0;mult<=multiplier;sh<=shift;zp<=zero_point;activation<=relu;state<=ISSUE;end
    end
    ISSUE: state<=WAIT_NPU;
    WAIT_NPU: if(npu_done) begin
     if(npu_error) begin error<=1;done<=1;state<=IDLE;end
     else begin held_result<=npu_result;state<=WRITE_RESULT;end
    end
    WRITE_RESULT: if(sub_ready) begin
     if(index==n-k) begin done<=1;state<=IDLE;end
     else begin index<=index+1'b1;state<=ISSUE;end
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
