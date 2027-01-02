// CPU-only simulation wrapper around the v14 register fabric.
// Use nmcu_soc directly for a different external bus master.
module nmcu_mcu #(
 parameter BANKS=4, DEPTH=256, AW=$clog2(BANKS*DEPTH), LANES=4,
 parameter SYS_RAM_WORDS=64, BOOT_ROM_WORDS=64, BOOT_ROM_FILE="",
 parameter [31:0] RESET_PC=32'h0000e000
)(
 input logic clk,rst,
 output logic halted,fault,
 output logic [31:0] pc_debug,
 output logic timer_irq,npu_irq,soc_irq
);
 logic req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready;
 logic [15:0] req_addr;
 logic [31:0] req_wdata,rsp_rdata;
 logic [3:0] req_wstrb;
 rv32_minimal #(.RESET_PC(RESET_PC)) cpu(
  .clk(clk),.rst(rst),.irq_external(soc_irq),.req_valid(req_valid),.req_write(req_write),.req_addr(req_addr),
  .req_wdata(req_wdata),.req_wstrb(req_wstrb),.req_ready(req_ready),
  .rsp_valid(rsp_valid),.rsp_error(rsp_error),.rsp_rdata(rsp_rdata),.rsp_ready(rsp_ready),
  .halted(halted),.fault(fault),.pc_debug(pc_debug)
 );
 nmcu_soc #(
  .BANKS(BANKS),.DEPTH(DEPTH),.AW(AW),.LANES(LANES),
  .SYS_RAM_WORDS(SYS_RAM_WORDS),.BOOT_ROM_WORDS(BOOT_ROM_WORDS),.BOOT_ROM_FILE(BOOT_ROM_FILE)
 ) fabric(
  .clk(clk),.rst(rst),.req_valid(req_valid),.req_write(req_write),.req_addr(req_addr),
  .req_wdata(req_wdata),.req_wstrb(req_wstrb),.req_ready(req_ready),
  .rsp_valid(rsp_valid),.rsp_error(rsp_error),.rsp_rdata(rsp_rdata),.rsp_ready(rsp_ready),
  .timer_irq(timer_irq),.npu_irq(npu_irq),.soc_irq(soc_irq)
 );
endmodule
