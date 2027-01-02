// Batched bank reads feed a configurable parallel NPU. Each INT8 uses one word.
// Host and DMA must be idle while the NPU owns the bank ports.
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
 localparam integer BW=(LANES+BANKS<=1)?1:$clog2(LANES+BANKS+1);
 logic [BANKS-1:0] req,we,ready,valid,active,active_q;
 logic [BANKS*AW-1:0] addr;
 logic [BANKS*AW-1:0] xaddr_q,waddr_q;
 logic [BANKS*32-1:0] wdata,rdata;
 logic dreq,dwe,dready,dvalid;logic [AW-1:0] daddr;logic [31:0] dwdata,drdata;
 logic engine_start,engine_valid,engine_ready,engine_out;
 logic signed [7:0] engine_result;
 logic [LANES*8-1:0] xs,ws;
 logic signed [31:0] mult_latched;logic [5:0] shift_latched;logic signed [7:0] zp_latched;logic relu_latched;
 logic [AW-1:0] xb,wb;logic [AW:0] len,group_index;
 logic [BW-1:0] batch_offset;
 logic [AW+1:0] operand_index [0:BANKS-1];
 logic [BW:0] lane_index [0:BANKS-1];
 logic [AW+1:0] xend,wend,next_group,next_batch_global;
 logic [BW:0] next_batch;
 logic npu_owner;
 typedef enum logic [3:0] {IDLE,VALIDATE_INPUTS,START_ENGINE,PREP_BATCH,XREQ,XWAIT,WREQ,WWAIT,FEED,WAIT_OUT} state_t;
 state_t state;
 assign xend={2'b0,xb}+{1'b0,len};assign wend={2'b0,wb}+{1'b0,len};
 assign next_group={1'b0,group_index}+(AW+2)'(LANES);
 assign next_batch={1'b0,batch_offset}+(BW+1)'(BANKS);
 assign next_batch_global={1'b0,group_index}+(AW+2)'(next_batch);
 // Keep the widely used ownership signal registered to reduce control fanout.
 assign npu_busy=npu_owner;
 assign host_ready=!npu_busy && ready[1];assign host_valid=!npu_busy && valid[1];assign host_rdata=rdata[32+:32];
 assign dready=!npu_busy && ready[0];assign dvalid=!npu_busy && valid[0];assign drdata=rdata[0+:32];
 assign engine_start=state==START_ENGINE;assign engine_valid=state==FEED;
 for(genvar p=0;p<BANKS;p=p+1) begin: port_indices
  // If every lane fits in one batch, its lane number is fixed. This avoids
  // variable lane-write multiplexers without changing the multi-batch path.
  if(LANES<=BANKS) assign lane_index[p]=(BW+1)'(p);
  else assign lane_index[p]={1'b0,batch_offset}+(BW+1)'(p);
  assign operand_index[p]={1'b0,group_index}+(AW+2)'(lane_index[p]);
  assign active[p]=(lane_index[p]<(BW+1)'(LANES)) && (operand_index[p]<{1'b0,len});
 end
 always_comb begin
  req='0;we='0;addr='0;wdata='0;
  if(state==XREQ || state==WREQ) begin
   for(integer p=0;p<BANKS;p=p+1) begin
    req[p]=active_q[p];
    addr[p*AW+:AW]=(state==XREQ)?xaddr_q[p*AW+:AW]:waddr_q[p*AW+:AW];
   end
  end else if(!npu_busy) begin
   req[0]=dreq;we[0]=dwe;addr[0+:AW]=daddr;wdata[0+:32]=dwdata;
   req[1]=host_req && !npu_start;we[1]=host_we;addr[AW+:AW]=host_addr;wdata[32+:32]=host_wdata;
  end
 end
 word_copy_dma #(.AW(AW),.WIDTH(32)) dma(.clk(clk),.rst(rst),.start(dma_start && !npu_busy && !npu_start),.src(dma_src),.dst(dma_dst),.count(dma_count),.busy(dma_busy),.done(dma_done),.error(dma_error),.req(dreq),.we(dwe),.addr(daddr),.wdata(dwdata),.ready(dready),.valid(dvalid),.rdata(drdata));
 banked_scratchpad #(.BANKS(BANKS),.DEPTH(DEPTH),.WIDTH(32),.AW(AW)) mem(.clk(clk),.rst(rst),.req(req),.we(we),.addr(addr),.wdata(wdata),.ready(ready),.valid(valid),.rdata(rdata));
 dot_engine #(.LANES(LANES)) engine(.clk(clk),.rst(rst),.start(engine_start),.length(len),.multiplier(mult_latched),.shift(shift_latched),.zero_point(zp_latched),.relu(relu_latched),.in_valid(engine_valid),.in_ready(engine_ready),.x(xs),.w(ws),.out_valid(engine_out),.out_ready(1'b1),.result(engine_result));
 always_ff @(posedge clk) begin
  if(rst) begin state<=IDLE;npu_owner<=0;npu_done<=0;npu_error<=0;npu_result<=0;xs<=0;ws<=0;mult_latched<=0;shift_latched<=0;zp_latched<=0;relu_latched<=0;xb<=0;wb<=0;len<=0;group_index<=0;batch_offset<=0;active_q<=0;xaddr_q<=0;waddr_q<=0;end
  else begin
   npu_done<=0;
   case(state)
    IDLE: if(npu_start && !dma_busy && !dma_start) begin
     npu_error<=0;npu_owner<=1;
     mult_latched<=multiplier;shift_latched<=shift;zp_latched<=zero_point;relu_latched<=relu;
     xb<=x_base;wb<=w_base;len<=length;group_index<=0;batch_offset<=0;xs<=0;ws<=0;
     state<=VALIDATE_INPUTS;
    end
    VALIDATE_INPUTS: if(len==0 || len>65535 || xend>BANKS*DEPTH || wend>BANKS*DEPTH) begin
     npu_error<=1;npu_done<=1;npu_owner<=0;state<=IDLE;
    end else state<=START_ENGINE;
    START_ENGINE: state<=PREP_BATCH;
    // Register addresses and masks before arbitration to shorten the memory path.
    PREP_BATCH: begin
     active_q<=active;
     for(integer p=0;p<BANKS;p=p+1) begin
      xaddr_q[p*AW+:AW]<=xb+operand_index[p][AW-1:0];
      waddr_q[p*AW+:AW]<=wb+operand_index[p][AW-1:0];
     end
     state<=XREQ;
    end
    // NPU ownership excludes host and DMA. Active addresses are in range and
    // consecutive, so each uses a different bank and is granted immediately.
    // The synchronous RAM presents each requested result in the next state.
    XREQ: state<=XWAIT;
    XWAIT: begin
     if(LANES<=BANKS) begin
      for(integer p=0;p<((LANES<BANKS)?LANES:BANKS);p=p+1)
       if(active_q[p]) xs[p*8+:8]<=rdata[p*32+:8];
     end else begin
      for(integer p=0;p<BANKS;p=p+1)
       if(active_q[p]) xs[lane_index[p]*8+:8]<=rdata[p*32+:8];
     end
     state<=WREQ;
    end
    WREQ: state<=WWAIT;
    WWAIT: begin
     if(LANES<=BANKS) begin
      for(integer p=0;p<((LANES<BANKS)?LANES:BANKS);p=p+1)
       if(active_q[p]) ws[p*8+:8]<=rdata[p*32+:8];
     end else begin
      for(integer p=0;p<BANKS;p=p+1)
       if(active_q[p]) ws[lane_index[p]*8+:8]<=rdata[p*32+:8];
     end
     if(LANES>BANKS && next_batch<(BW+1)'(LANES) && next_batch_global<{1'b0,len}) begin batch_offset<=next_batch[BW-1:0];state<=PREP_BATCH;end
     else state<=FEED;
    end
    FEED: if(engine_ready) begin
     if(next_group>={1'b0,len})state<=WAIT_OUT;
     else begin group_index<=next_group[AW:0];batch_offset<=0;state<=PREP_BATCH;end
    end
    WAIT_OUT: if(engine_out) begin npu_result<=engine_result;npu_done<=1;npu_owner<=0;state<=IDLE;end
    default:begin npu_owner<=0;state<=IDLE;end
   endcase
  end
 end
endmodule

