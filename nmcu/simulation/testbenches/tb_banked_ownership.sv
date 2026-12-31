// Host and DMA attempts must not disturb an in-flight banked dot product.
module tb_banked_ownership;
 localparam AW=6;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,npu_start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=50,x_base=0,w_base=24;
 logic [AW:0] dma_count=1,length=16;
 logic [31:0] host_wdata=0,host_rdata;
 logic signed [31:0] multiplier=1;
 logic [5:0] shift=0;
 logic signed [7:0] zero_point=0,npu_result;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,npu_busy,npu_done,npu_error;
 banked_dot_subsystem #(.BANKS(4),.DEPTH(16),.LANES(4)) dut(.*);
 task automatic wr(input integer a,input integer v);
  @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
  do @(negedge clk);while(!host_ready);
  host_req=0;host_we=0;
 endtask
 task automatic rd(input integer a,input integer v);
  @(negedge clk);host_req=1;host_we=0;host_addr=a;
  do @(negedge clk);while(!host_ready);
  host_req=0;
  if(!host_valid || $signed(host_rdata)!==v)
   $fatal(1,"bad read addr=%0d got=%0d expected=%0d",a,$signed(host_rdata),v);
 endtask
 initial begin
  repeat(2) @(negedge clk);rst=0;
  for(integer i=0;i<16;i=i+1) begin wr(i,1);wr(24+i,2);end
  wr(50,77);
  @(negedge clk);npu_start=1;
  @(negedge clk);npu_start=0;
  if(!npu_busy) $fatal(1,"NPU did not start");
  host_req=1;host_we=1;host_addr=0;host_wdata=99;dma_start=1;
  repeat(4) begin
   @(negedge clk);
   if(!npu_busy || host_ready || host_valid || dma_busy || dma_done)
    $fatal(1,"host or DMA was accepted during NPU ownership");
   dma_start=0;
  end
  host_req=0;host_we=0;
  while(!npu_done) @(negedge clk);
  if(npu_error || $signed(npu_result)!==32) $fatal(1,"NPU result changed under contention");
  repeat(2) begin @(negedge clk);if(dma_busy || dma_done) $fatal(1,"DMA started late");end
  rd(0,1);rd(50,77);
  $display("PASS host and DMA attempts cannot disturb NPU-owned banks");$finish;
 end
 initial begin #100000;$fatal(1,"timeout");end
endmodule
