// Banked memory, DMA and NPU integration. Inputs and weights occupy low bytes.
module banked_dot_subsystem #(parameter BANKS=4,DEPTH=256,AW=$clog2(BANKS*DEPTH),LANES=8)(
 input logic clk,rst,
 input logic host_req,host_we,input logic [AW-1:0] host_addr,input logic [31:0] host_wdata,
 output logic host_ready,host_valid,output logic [31:0] host_rdata,
 input logic dma_start,input logic [AW-1:0] dma_src,dma_dst,input logic [AW:0] dma_count,
 output logic dma_busy,dma_done,dma_error,
 input logic npu_start,input logic [AW-1:0] x_base,w_base,input logic [AW:0] length,
 input logic signed [31:0] multiplier,input logic [5:0] shift,input logic signed [7:0] zero_point,input logic relu,
 output logic npu_busy,npu_done,npu_error,output logic signed [7:0] npu_result
);
 logic [BANKS-1:0] req,we,ready,valid;
 logic [BANKS*AW-1:0] addr;
 logic [BANKS*32-1:0] wdata,rdata;
 logic dreq,dwe,dready,dvalid; logic [AW-1:0] daddr;logic [31:0] dwdata,drdata;
 logic engine_start,engine_valid,engine_ready,engine_out;
 logic signed [7:0] engine_result;
 logic [LANES*8-1:0] xs,ws;
 logic signed [31:0] mult_latched; logic [5:0] shift_latched; logic signed [7:0] zp_latched; logic relu_latched;
 logic [AW-1:0] xb,wb;logic [AW:0] len,index;
 localparam integer LANE_W=(LANES<=1)?1:$clog2(LANES);
 logic [LANE_W-1:0] lane;
 typedef enum logic [3:0] {IDLE,START_ENGINE,XREQ,XWAIT,WREQ,WWAIT,FEED,WAIT_OUT} state_t;
 state_t state;
 logic [AW+1:0] xend,wend;
 assign xend={2'b0,x_base}+{1'b0,length};assign wend={2'b0,w_base}+{1'b0,length};
 assign npu_busy=(state!=IDLE);
 assign host_ready=ready[1];assign host_valid=valid[1];assign host_rdata=rdata[32+:32];
 assign dready=ready[0];assign dvalid=valid[0];assign drdata=rdata[0+:32];
 assign engine_start=state==START_ENGINE;assign engine_valid=(state==FEED) && (lane==LANES-1 || index+1'b1==len);
 always_comb begin
 req='0;we='0;addr='0;wdata='0;
 req[0]=dreq;we[0]=dwe;addr[0+:AW]=daddr;wdata[0+:32]=dwdata;
 req[1]=host_req && !npu_busy && !npu_start;we[1]=host_we;addr[AW+:AW]=host_addr;wdata[32+:32]=host_wdata;
 req[2]=(state==XREQ || state==WREQ);addr[2*AW+:AW]=(state==XREQ)?xb+index:wb+index;
 end
 word_copy_dma #(.AW(AW),.WIDTH(32)) dma(.clk(clk),.rst(rst),.start(dma_start && !npu_busy && !npu_start),.src(dma_src),.dst(dma_dst),.count(dma_count),.busy(dma_busy),.done(dma_done),.error(dma_error),.req(dreq),.we(dwe),.addr(daddr),.wdata(dwdata),.ready(dready),.valid(dvalid),.rdata(drdata));
 banked_scratchpad #(.BANKS(BANKS),.DEPTH(DEPTH),.WIDTH(32),.AW(AW)) mem(.clk(clk),.rst(rst),.req(req),.we(we),.addr(addr),.wdata(wdata),.ready(ready),.valid(valid),.rdata(rdata));
 dot_engine #(.LANES(LANES)) engine(.clk(clk),.rst(rst),.start(engine_start),.length(len),.multiplier(mult_latched),.shift(shift_latched),.zero_point(zp_latched),.relu(relu_latched),.in_valid(engine_valid),.in_ready(engine_ready),.x(xs),.w(ws),.out_valid(engine_out),.out_ready(1'b1),.result(engine_result));
 always_ff @(posedge clk) begin
 if(rst) begin state<=IDLE;npu_done<=0;npu_error<=0;npu_result<=0;xs<=0;ws<=0;mult_latched<=0;shift_latched<=0;zp_latched<=0;relu_latched<=0;xb<=0;wb<=0;len<=0;index<=0;lane<=0;end
 else begin
 npu_done<=0;
 case(state)
 IDLE: if(npu_start && !dma_busy && !dma_start) begin
 npu_error<=0;
 if(length==0 || length>65535 || xend>BANKS*DEPTH || wend>BANKS*DEPTH) begin npu_error<=1;npu_done<=1;end
 else begin mult_latched<=multiplier;shift_latched<=shift;zp_latched<=zero_point;relu_latched<=relu;xb<=x_base;wb<=w_base;len<=length;index<=0;lane<=0;xs<=0;ws<=0;state<=START_ENGINE;end
 end
 START_ENGINE: state<=XREQ;
 XREQ: if(ready[2]) state<=XWAIT;
 XWAIT: if(valid[2]) begin xs[lane*8+:8]<=rdata[64+:8];state<=WREQ;end
 WREQ: if(ready[2]) state<=WWAIT;
 WWAIT: if(valid[2]) begin ws[lane*8+:8]<=rdata[64+:8];state<=FEED;end
 FEED: if(lane==LANES-1 || index+1'b1==len) begin
 if(engine_ready) begin
  if(index+1'b1==len) state<=WAIT_OUT;
  else begin index<=index+1'b1;lane<=0;state<=XREQ;end
 end
 end else begin index<=index+1'b1;lane<=lane+1'b1;state<=XREQ;end
 WAIT_OUT: if(engine_out) begin npu_result<=engine_result;npu_done<=1;state<=IDLE;end
 default: state<=IDLE;
 endcase
 end
 end
endmodule
