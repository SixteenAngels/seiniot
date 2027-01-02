// Firmware-driven timer-to-controller-to-CPU interrupt and MRET smoke test.
module tb_nmcu_irq #(parameter LANES=4);
 logic clk=0,rst=1,halted,fault,timer_irq,npu_irq,soc_irq;
 logic [31:0] pc_debug;
 logic saw_timer=0,saw_irq=0,saw_return=0;
 always #5 clk=~clk;
 nmcu_mcu #(
  .BANKS(4),.DEPTH(16),.LANES(LANES),.SYS_RAM_WORDS(16),.BOOT_ROM_WORDS(64),
  .BOOT_ROM_FILE("nmcu/simulation/testbenches/data/v14_irq_boot.hex")
 ) dut(.*);
 always @(posedge clk) begin
  if(rst) begin saw_timer<=0;saw_irq<=0;saw_return<=0;end
  else begin
   if(timer_irq) saw_timer<=1;
   if(soc_irq) saw_irq<=1;
   if(dut.req_valid && dut.req_ready && dut.req_write && dut.req_addr==16'hc008) begin
    if(!saw_irq || dut.req_wdata!==99) $fatal(1,"main program did not return from handler");
    saw_return<=1;
   end
  end
 end
 task automatic run_image;
  integer cycles;
  begin
   cycles=0;
   while(!halted && cycles<10000) begin @(negedge clk);cycles=cycles+1;end
   if(!halted || fault || !saw_timer || !saw_irq || !saw_return || timer_irq || soc_irq || npu_irq)
    $fatal(1,"timer IRQ test failed pc=%h fault=%b timer=%b irq=%b",pc_debug,fault,timer_irq,soc_irq);
   if(dut.fabric.system_ram[0]!==32'h8000000b || dut.fabric.system_ram[1]!==32'h0000e03c ||
      dut.fabric.system_ram[2]!==99)
    $fatal(1,"timer IRQ cause, saved PC or resumed result mismatch %h %h %h",
     dut.fabric.system_ram[0],dut.fabric.system_ram[1],dut.fabric.system_ram[2]);
   $display("BENCH_IRQ,%0d,%0d",LANES,cycles);
  end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=0;run_image();
  @(negedge clk);rst=1;repeat(3) @(negedge clk);rst=0;run_image();
  $display("PASS v14 %0d-lane timer interrupt entry, acknowledge, return and reset",LANES);$finish;
 end
 initial begin #1000000;$fatal(1,"timer IRQ test timeout");end
endmodule
