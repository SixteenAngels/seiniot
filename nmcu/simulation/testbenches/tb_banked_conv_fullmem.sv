// Full 1024-word configuration and a long kernel, not reduced-memory smoke test.
module tb_banked_conv_fullmem;
 localparam AW=10;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,input_base=0,weight_base=511,output_base=1022;
 logic [AW:0] dma_count=0,samples=511,taps=511;
 logic [31:0] host_wdata=0,host_rdata;logic signed [31:0] multiplier=1;
 logic [5:0] shift=16;logic signed [7:0] zero_point=0;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,busy,done,error;
 banked_conv1d #(.BANKS(4),.DEPTH(256),.LANES(4)) dut(.*);
 task automatic wr(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
 do @(negedge clk); while(!host_ready);host_req=0;host_we=0;
 endtask
 initial begin
 repeat(2) @(negedge clk);rst=0;
 for(integer i=0;i<511;i=i+1) begin wr(i,-128);wr(511+i,127);end
 @(negedge clk);start=1;@(negedge clk);start=0;
 while(!done) @(negedge clk);
 if(error)$fatal(1,"full memory job failed");
 @(negedge clk);host_req=1;host_we=0;host_addr=1022;
 do @(negedge clk);while(!host_ready);host_req=0;
 if(!host_valid || $signed(host_rdata)!==-127)$fatal(1,"long convolution got %0d expected -127",$signed(host_rdata));
 $display("PASS full memory 511-tap signed convolution");$finish;
 end
 initial begin #2000000;$fatal(1,"timeout");end
endmodule
