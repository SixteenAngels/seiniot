// Byte-stream test top. This is not an SPI PHY or clock-domain bridge.
module nmcu_stream_top #(parameter BANKS=4,DEPTH=256,AW=$clog2(BANKS*DEPTH),LANES=4,TIMEOUT=4096)(
 input logic clk,rst,
 input logic rx_valid,input logic [7:0] rx_data,output logic rx_ready,
 output logic tx_valid,output logic [7:0] tx_data,input logic tx_ready,
 output logic irq
);
 logic req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
 logic [15:0] req_addr;logic [31:0] req_wdata,rsp_rdata;
 nmcu_frame_bridge #(.TIMEOUT(TIMEOUT)) frame(.clk(clk),.rst(rst),.rx_valid(rx_valid),.rx_data(rx_data),.rx_ready(rx_ready),
  .tx_valid(tx_valid),.tx_data(tx_data),.tx_ready(tx_ready),.req_valid(req_valid),.req_write(req_write),.req_addr(req_addr),
  .req_wdata(req_wdata),.req_ready(req_ready),.rsp_valid(rsp_valid),.rsp_error(rsp_error),.rsp_rdata(rsp_rdata),.rsp_ready(rsp_ready));
 nmcu_mmio #(.BANKS(BANKS),.DEPTH(DEPTH),.AW(AW),.LANES(LANES)) core(.clk(clk),.rst(rst),.req_valid(req_valid),.req_write(req_write),
  .req_addr(req_addr),.req_wdata(req_wdata),.req_ready(req_ready),.rsp_valid(rsp_valid),.rsp_error(rsp_error),.rsp_rdata(rsp_rdata),.rsp_ready(rsp_ready),.irq(irq));
endmodule
