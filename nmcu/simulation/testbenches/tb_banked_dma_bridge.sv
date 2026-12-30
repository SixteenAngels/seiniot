module tb_banked_dma_bridge;
 localparam AW=6;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0;
 logic [AW:0] dma_count=0;
 logic [31:0] host_wdata=0,host_rdata;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error;
 banked_dma_bridge #(.BANKS(4),.DEPTH(16)) dut(.*);
 task automatic wr(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
 do @(negedge clk); while(!host_ready);
 host_req=0;host_we=0;
 endtask
 task automatic rd(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=0;host_addr=a;
 do @(negedge clk); while(!host_ready);
 host_req=0;
 if(!host_valid || host_rdata!==v) $fatal(1,"bad read");
 endtask
 initial begin
 repeat(2) @(negedge clk);rst=0;
 wr(0,11);wr(1,22);wr(2,33);wr(3,44);
 @(negedge clk);dma_src=0;dma_dst=16;dma_count=4;dma_start=1;
 @(negedge clk);dma_start=0;
 while(!dma_done) @(negedge clk);
 if(dma_error)$fatal(1,"dma failed");
 rd(16,11);rd(17,22);rd(18,33);rd(19,44);
 $display("PASS banked DMA bridge");$finish;
 end
 initial begin #10000;$fatal(1,"timeout");end
endmodule
