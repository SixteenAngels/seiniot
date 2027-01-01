module tb_dot_engine;
logic clk=0,rst=1,start=0,in_valid=0,in_ready,out_valid,out_ready=0,relu=0;
always #5 clk=~clk;
logic [15:0] length=10;
logic signed [31:0] multiplier=1;
logic [5:0] shift=0;
logic signed [7:0] zero_point=0,result;
logic [63:0] x={8{8'd2}},w={8{8'd3}};
dot_engine dut(.*);
initial begin
 @(negedge clk); rst=0; start=1;
 @(negedge clk); start=0; in_valid=1;
 if(!in_ready) $fatal(1,"not ready");
 @(negedge clk);
 @(negedge clk); in_valid=0;
 while(!out_valid) @(negedge clk);
 if(result!==8'd60) $fatal(1,"tail mismatch");
 repeat(3) begin @(negedge clk); if(!out_valid || result!==8'd60) $fatal(1,"backpressure"); end
 out_ready=1; @(negedge clk); out_ready=0;
 if(out_valid) $fatal(1,"output not consumed");
 length=0; start=1; @(negedge clk); start=0;
 while(!out_valid) @(negedge clk);
 if(result!==0) $fatal(1,"zero length");
 $display("PASS dot engine"); $finish;
end
initial begin #1000; $fatal(1,"timeout"); end
endmodule
