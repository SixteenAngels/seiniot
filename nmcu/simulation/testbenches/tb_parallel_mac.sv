module tb_parallel_mac;
logic clk=0,rst=1,clear=0,enable=0;
always #5 clk=~clk;
logic [7:0] mask=255;
logic [63:0] x=0,w=0;
logic signed [31:0] acc,multiplier=1;
logic [5:0] shift=0;
logic signed [7:0] zero_point=0,result;
logic relu=0;
parallel_mac dut(.*);
requantize q(.*);
integer expected;
initial begin
 @(negedge clk); rst=0; enable=1;
 for(integer t=0;t<1000;t=t+1) begin
 expected=0; mask=$random;
 for(integer i=0;i<8;i=i+1) begin
 x[i*8+:8]=$random; w[i*8+:8]=$random;
 if(mask[i]) expected=expected+$signed(x[i*8+:8])*$signed(w[i*8+:8]);
 end
 clear=1; @(negedge clk); clear=0;
 @(negedge clk);
 if(acc!==expected) $fatal(1,"MAC mismatch");
 if($signed(result)!==(expected>127?127:expected< -128?-128:expected)) $fatal(1,"saturation mismatch");
 end
 $display("PASS MAC and saturation"); $finish;
end
endmodule
