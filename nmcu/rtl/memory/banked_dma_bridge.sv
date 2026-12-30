// DMA requester 0 and host requester 1 share the banked scratchpad.
// Requesters must hold requests until accepted; reads return on valid.
module banked_dma_bridge #(parameter BANKS=4, DEPTH=256, AW=$clog2(BANKS*DEPTH))(
 input logic clk,rst,
 input logic host_req,host_we,input logic [AW-1:0] host_addr,input logic [31:0] host_wdata,
 output logic host_ready,host_valid,output logic [31:0] host_rdata,
 input logic dma_start,input logic [AW-1:0] dma_src,dma_dst,input logic [AW:0] dma_count,
 output logic dma_busy,dma_done,dma_error
);
 logic dreq,dwe,dready,dvalid;
 logic [AW-1:0] daddr;
 logic [31:0] dwdata,drdata;
 logic [BANKS-1:0] req,we,ready,valid;
 logic [BANKS*AW-1:0] addr;
 logic [BANKS*32-1:0] wdata,rdata;
 always_comb begin
  req='0;we='0;addr='0;wdata='0;
  req[0]=dreq;we[0]=dwe;addr[0+:AW]=daddr;wdata[0+:32]=dwdata;
  req[1]=host_req;we[1]=host_we;addr[AW+:AW]=host_addr;wdata[32+:32]=host_wdata;
 end
 assign dready=ready[0];assign dvalid=valid[0];assign drdata=rdata[0+:32];
 assign host_ready=ready[1];assign host_valid=valid[1];assign host_rdata=rdata[32+:32];
 word_copy_dma #(.AW(AW),.WIDTH(32)) dma(.clk(clk),.rst(rst),.start(dma_start),.src(dma_src),.dst(dma_dst),.count(dma_count),.busy(dma_busy),.done(dma_done),.error(dma_error),.req(dreq),.we(dwe),.addr(daddr),.wdata(dwdata),.ready(dready),.valid(dvalid),.rdata(drdata));
 banked_scratchpad #(.BANKS(BANKS),.DEPTH(DEPTH),.WIDTH(32),.AW(AW)) memory(.clk(clk),.rst(rst),.req(req),.we(we),.addr(addr),.wdata(wdata),.ready(ready),.valid(valid),.rdata(rdata));
endmodule
