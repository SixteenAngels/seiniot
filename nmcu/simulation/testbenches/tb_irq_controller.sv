module tb_irq_controller;
 logic clk=0,rst=1,req=0,write=0;
 logic [1:0] sources=0;
 logic [3:0] addr=0,wstrb=0;
 logic [31:0] wdata=0,rdata;
 logic ready,error,irq;
 always #5 clk=~clk;
 irq_controller dut(.*);
 task automatic wr(input [3:0] a,input [31:0] v,input [3:0] s);
  @(negedge clk);req=1;write=1;addr=a;wdata=v;wstrb=s;#1;
  if(!ready || error) $fatal(1,"interrupt write rejected %h",a);
  @(negedge clk);req=0;write=0;
 endtask
 task automatic rd(input [3:0] a,input [31:0] expected);
  @(negedge clk);req=1;write=0;addr=a;#1;
  if(!ready || error || rdata!==expected) $fatal(1,"interrupt read %h got %h expected %h",a,rdata,expected);
  @(negedge clk);req=0;
 endtask
 task automatic bad(input logic wr_access,input [3:0] a);
  @(negedge clk);req=1;write=wr_access;addr=a;wstrb=4'hf;#1;
  if(!ready || !error) $fatal(1,"invalid interrupt access accepted %h",a);
  @(negedge clk);req=0;write=0;
 endtask
 initial begin
  repeat(2) @(negedge clk);rst=0;
  @(negedge clk);sources=1;@(negedge clk);sources=0;
  rd(0,1);if(irq) $fatal(1,"masked event asserted IRQ");
  wr(4,1,4'hf);if(!irq) $fatal(1,"enabled pending event did not assert IRQ");
  wr(4,3,0);rd(4,1);
  @(negedge clk);sources=1;
  wr(8,1,4'hf);rd(0,1);
  if(!irq) $fatal(1,"active event was lost on clear");
  @(negedge clk);sources=0;
  wr(8,1,4'hf);rd(0,0);if(irq) $fatal(1,"cleared event remained active");
  @(negedge clk);sources=2;@(negedge clk);sources=0;
  rd(0,2);rd(12,0);if(irq) $fatal(1,"second source should be masked");
  wr(4,3,4'hf);rd(12,2);if(!irq) $fatal(1,"second source did not assert IRQ");
  @(negedge clk);sources=2;
  wr(8,2,4'hf);rd(0,2);
  @(negedge clk);sources=0;
  wr(8,2,4'hf);rd(0,0);if(irq) $fatal(1,"second source did not clear");
  bad(1,0);bad(0,8);bad(0,1);
  @(negedge clk);sources=3;@(negedge clk);rst=1;sources=0;
  @(negedge clk);rst=0;
  rd(0,0);rd(4,0);if(irq) $fatal(1,"interrupt reset failed");
  $display("PASS interrupt latching, masking, clear precedence and errors");$finish;
 end
 initial begin #10000;$fatal(1,"interrupt test timeout");end
endmodule
