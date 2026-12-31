module tb_banked_dot_subsystem;
 localparam AW=6;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,npu_start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,x_base=0,w_base=16;
 logic [AW:0] dma_count=0,length=10;
 logic [31:0] host_wdata=0,host_rdata;
 logic signed [31:0] multiplier=1;
 logic [5:0] shift=0;logic signed [7:0] zero_point=0,npu_result;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,npu_busy,npu_done,npu_error;
 banked_dot_subsystem #(.BANKS(4),.DEPTH(16)) dut(.*);
 task automatic wr(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
 do @(negedge clk); while(!host_ready);
 host_req=0;host_we=0;
 endtask
 initial begin
 repeat(2) @(negedge clk);rst=0;
 for(integer i=0;i<10;i=i+1) begin wr(i,2);wr(16+i,3);end
 @(negedge clk);npu_start=1;
 @(negedge clk);npu_start=0;
 while(!npu_done) @(negedge clk);
 if(npu_error || npu_result!==60) $fatal(1,"dot result %0d",npu_result);
 length=0;
 @(negedge clk);npu_start=1;
 @(negedge clk);npu_start=0;
 while(!npu_done) @(negedge clk);
 if(!npu_error) $fatal(1,"zero length accepted");
 $display("PASS banked NPU");$finish;
 end
 initial begin #30000;$fatal(1,"timeout");end
endmodule
