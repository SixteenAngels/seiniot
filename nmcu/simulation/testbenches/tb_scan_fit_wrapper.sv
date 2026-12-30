module tb_scan_fit_wrapper;
 reg clk=0,rst=1,scan_in=0,shift_in=0,commit_inputs=0,capture_outputs=0,shift_out=0;
 wire scan_out;
 reg [175:0] pattern=176'h123456789abcdef123456789abcdef123456789abcde;
 always #5 clk=~clk;
 scan_fit_wrapper dut(.*);
 initial begin
  repeat(2) @(negedge clk);rst=0;
  for(integer i=175;i>=0;i=i-1) begin
   scan_in=pattern[i];shift_in=1;@(negedge clk);
  end
  shift_in=0;commit_inputs=1;@(negedge clk);commit_inputs=0;
  if(dut.controls!==pattern)$fatal(1,"scan input ordering");
  $display("PASS fit-only scan wrapper");$finish;
 end
 initial begin #10000;$fatal(1,"timeout");end
endmodule
