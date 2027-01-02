module tb_nmcu_mcu #(parameter LANES=4);
 logic clk=0,rst=1,halted,fault,timer_irq,npu_irq,soc_irq;
 logic [31:0] pc_debug;
 logic [3:0] seen=0;
 logic [2:0] byte_seen=0;
 logic dma_started=0,dma_cleared=0,conv_started=0;
 integer writes=0;
 always #5 clk=~clk;
 nmcu_mcu #(
  .BANKS(4),.DEPTH(16),.LANES(LANES),.SYS_RAM_WORDS(16),.BOOT_ROM_WORDS(64),
  .BOOT_ROM_FILE("nmcu/simulation/testbenches/data/v14_cpu_boot.hex")
 ) dut(.*);
 always @(posedge clk) begin
  if(rst) begin seen<=0;byte_seen<=0;writes<=0;dma_started<=0;dma_cleared<=0;conv_started<=0;end
  else if(dut.req_valid && dut.req_ready && dut.req_write) begin
   if(dut.req_addr==16'h0008) begin
    case(dut.req_wdata)
     2: dma_started<=1;
     8: begin if(!dma_started) $fatal(1,"DMA clear before start");dma_cleared<=1;end
     1: begin if(!dma_started || !dma_cleared) $fatal(1,"convolution before DMA");conv_started<=1;end
     default: $fatal(1,"unexpected accelerator command");
    endcase
   end
   if(dut.req_addr>=16'hc000 && dut.req_addr<=16'hc010) begin
    writes<=writes+1;
    case(dut.req_addr)
     16'hc000: begin if(dut.req_wstrb!==4'hf || dut.req_wdata!==4) $fatal(1,"CPU result 0");seen[0]<=1;end
     16'hc004: begin if(dut.req_wstrb!==4'hf || dut.req_wdata!==32'hfffffff9) $fatal(1,"CPU result 1");seen[1]<=1;end
     16'hc008: begin if(dut.req_wstrb!==4'hf || dut.req_wdata!==2) $fatal(1,"CPU result 2");seen[2]<=1;end
     16'hc00c: case(dut.req_wstrb)
      4'b0001: begin if(dut.req_wdata[7:0]!==8'hff) $fatal(1,"byte 0");byte_seen[0]<=1;end
      4'b0010: begin if(dut.req_wdata[15:8]!==8'h7e) $fatal(1,"byte 1");byte_seen[1]<=1;end
      4'b1100: begin if(dut.req_wdata[31:16]!==16'h0123) $fatal(1,"upper half");byte_seen[2]<=1;end
      default: $fatal(1,"unexpected byte strobe");
     endcase
     16'hc010: begin if(dut.req_wstrb!==4'hf || dut.req_wdata!==32'h01237eff) $fatal(1,"assembled CPU word");seen[3]<=1;end
     default: $fatal(1,"unexpected system RAM write");
    endcase
   end
  end
 end
 task automatic execute_program;
  integer cycles;
  begin
   cycles=0;
   while(!halted && cycles<100000) begin @(negedge clk);cycles=cycles+1;end
   if(!halted || fault) $fatal(1,"CPU did not reach EBREAK, pc=%h fault=%b",pc_debug,fault);
   if(seen!==4'b1111 || byte_seen!==3'b111 || writes!=7 || !npu_irq || !dma_started || !dma_cleared || !conv_started)
    $fatal(1,"CPU DMA, result writes or NPU completion missing");
   if(dut.fabric.system_ram[0]!==4 || dut.fabric.system_ram[1]!==32'hfffffff9 ||
      dut.fabric.system_ram[2]!==2 || dut.fabric.system_ram[3]!==32'h01237eff ||
      dut.fabric.system_ram[4]!==32'h01237eff) $fatal(1,"CPU system RAM contents");
   if(timer_irq) $fatal(1,"unexpected timer interrupt");
   if(soc_irq) $fatal(1,"masked interrupt controller output asserted");
   $display("BENCH_CPU,%0d,%0d",LANES,cycles);
  end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=0;
  execute_program();
  // Reset aborts/restarts the CPU and clears device status; RAM is overwritten.
  @(negedge clk);rst=1;repeat(3) @(negedge clk);rst=0;
  execute_program();
  $display("PASS v14 CPU boot, DMA, %0d-lane convolution, subword RAM and reset",LANES);$finish;
 end
 initial begin #2000000;$fatal(1,"CPU system timeout");end
endmodule
