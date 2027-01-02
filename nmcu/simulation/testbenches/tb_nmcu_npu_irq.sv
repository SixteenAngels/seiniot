// CPU interrupt handlers acknowledge DMA and NPU completion in sequence.
module tb_nmcu_npu_irq #(parameter LANES=4);
 logic clk=0,rst=1,halted,fault,timer_irq,npu_irq,soc_irq;
 logic [31:0] pc_debug;
 logic dma_started=0,dma_cleared=0,conv_started=0,conv_cleared=0,previous_irq=0;
 integer irq_edges=0;
 always #5 clk=~clk;
 nmcu_mcu #(
  .BANKS(4),.DEPTH(16),.LANES(LANES),.SYS_RAM_WORDS(16),.BOOT_ROM_WORDS(128),
  .BOOT_ROM_FILE("nmcu/simulation/testbenches/data/v14_npu_irq_boot.hex")
 ) dut(.*);
 always @(posedge clk) begin
  if(rst) begin
   dma_started<=0;dma_cleared<=0;conv_started<=0;conv_cleared<=0;previous_irq<=0;irq_edges<=0;
  end else begin
   previous_irq<=soc_irq;
   if(soc_irq && !previous_irq) irq_edges<=irq_edges+1;
   if(dut.req_valid && dut.req_ready && dut.req_write && dut.req_addr==16'h0008) begin
    case(dut.req_wdata)
     2: begin if(dma_started) $fatal(1,"DMA started twice");dma_started<=1;end
     8: begin if(!dma_started || dma_cleared) $fatal(1,"unexpected DMA clear");dma_cleared<=1;end
     1: begin if(!dma_cleared || conv_started) $fatal(1,"convolution start order");conv_started<=1;end
     4: begin if(!conv_started || conv_cleared) $fatal(1,"unexpected NPU clear");conv_cleared<=1;end
     default: $fatal(1,"unexpected accelerator command %h",dut.req_wdata);
    endcase
   end
  end
 end
 task automatic run_image;
  integer cycles;
  begin
   cycles=0;
   while(!halted && cycles<15000) begin @(negedge clk);cycles=cycles+1;end
   if(!halted || fault || !dma_started || !dma_cleared || !conv_started || !conv_cleared ||
      irq_edges!=2 || timer_irq || npu_irq || soc_irq)
    $fatal(1,"DMA/NPU IRQ failed pc=%h fault=%b flags=%b%b%b%b edges=%0d",pc_debug,fault,
     dma_started,dma_cleared,conv_started,conv_cleared,irq_edges);
   if(dut.fabric.system_ram[0]!==4 || dut.fabric.system_ram[1]!==32'hfffffff9 ||
      dut.fabric.system_ram[2]!==2 || (dut.fabric.system_ram[3]&32'h14)!==32'h04)
    $fatal(1,"DMA/NPU IRQ result or handler status mismatch");
   $display("BENCH_NPU_IRQ,%0d,%0d",LANES,cycles);
  end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=0;run_image();
  @(negedge clk);rst=1;repeat(3) @(negedge clk);rst=0;run_image();
  $display("PASS v14 %0d-lane firmware-driven DMA/NPU interrupts, convolution and reset",LANES);$finish;
 end
 initial begin #2000000;$fatal(1,"DMA/NPU IRQ test timeout");end
endmodule
