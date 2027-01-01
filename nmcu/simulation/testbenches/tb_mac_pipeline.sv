module tb_mac_pipeline;
 logic clk=0,rst=1,clear=0,enable=0;always #5 clk=~clk;
 logic [3:0] mask=0;logic [31:0] x=0,w=0;logic signed [31:0] acc;
 integer seed=81819,expected=0,a,b,delta;
 parallel_mac_pipe #(.LANES(4)) dut(.*);
 initial begin
 repeat(2) @(negedge clk);rst=0;
 for(integer t=0;t<1000;t=t+1) begin
  @(negedge clk);enable=($random(seed)&3)!=0;mask=$random(seed);delta=0;
  for(integer i=0;i<4;i=i+1) begin
   a=($random(seed)&255)-128;b=($random(seed)&255)-128;
   x[i*8+:8]=a;w[i*8+:8]=b;
   if(enable && mask[i])delta=delta+a*b;
  end
  expected=expected+delta;
 end
 @(negedge clk);enable=0;repeat(2) @(negedge clk);
 if(acc!==expected)$fatal(1,"pipeline got=%0d expected=%0d",acc,expected);
 @(negedge clk);clear=1;@(negedge clk);clear=0;
 if(acc!==0)$fatal(1,"clear failed");
 @(negedge clk);enable=1;mask=4'hf;x=32'h80808080;w=32'h80808080;
 @(negedge clk);enable=0;repeat(2) @(negedge clk);
 if(acc!==65536)$fatal(1,"positive lane bound failed");
 @(negedge clk);clear=1;@(negedge clk);clear=0;enable=1;x=32'h80808080;w=32'h7f7f7f7f;
 @(negedge clk);enable=0;repeat(2) @(negedge clk);
 if(acc!==-65024)$fatal(1,"negative lane bound failed");
 $display("PASS pipelined MAC with continuous traffic and bubbles");$finish;
 end
 initial begin #30000;$fatal(1,"timeout");end
endmodule
