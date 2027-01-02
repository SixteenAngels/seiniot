// Fit-only wrapper. The test boot image is included; no physical pinout or
// host transport is provided by this exploratory top.
module v14_mcu_fit_top #(parameter LANES=4)(
 input logic clk,rst,
 output logic halted,fault,timer_irq,npu_irq,soc_irq,pc_parity
);
 logic [31:0] pc_debug;
 assign pc_parity=^pc_debug;
 nmcu_mcu #(
  .BANKS(4),.DEPTH(256),.LANES(LANES),.SYS_RAM_WORDS(64),.BOOT_ROM_WORDS(64),
  .BOOT_ROM_FILE("nmcu/simulation/testbenches/data/v14_cpu_boot.hex")
 ) mcu(.*);
endmodule
