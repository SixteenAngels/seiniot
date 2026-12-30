module tb_conv1d_top;
 localparam AW=6;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,conv_start=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,input_base=0,weight_base=0,output_base=0;
 logic [31:0] host_wdata=0,host_rdata;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,conv_busy,conv_done,conv_error;
 logic [AW:0] dma_count=0,samples=0,taps=0;
 conv1d_top #(.AW(AW)) dut(.*);
 task automatic wr(input integer a,input integer v);
  @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
  #1;if(!host_ready)$fatal(1,"host write blocked");
  @(negedge clk);host_req=0;host_we=0;
 endtask
 task automatic rd(input integer a,input integer v);
  @(negedge clk);host_req=1;host_we=0;host_addr=a;
  #1;if(!host_ready)$fatal(1,"host read blocked");
  @(negedge clk);if(!host_valid || $signed(host_rdata)!==v)$fatal(1,"read %0d got %0d expected %0d",a,$signed(host_rdata),v);
  host_req=0;
 endtask
 task automatic run_dma(input integer s,input integer d,input integer c,input logic expect_error);
  @(negedge clk);dma_src=s;dma_dst=d;dma_count=c;dma_start=1;
  @(negedge clk);dma_start=0;
  while(!dma_done) @(negedge clk);
  if(dma_error!==expect_error)$fatal(1,"DMA error status");
 endtask
 task automatic run_conv(input integer ib,input integer wb,input integer ob,input integer n,input integer k,input logic expect_error);
  @(negedge clk);input_base=ib;weight_base=wb;output_base=ob;samples=n;taps=k;conv_start=1;
  @(negedge clk);conv_start=0;
  while(!conv_done) begin
   if(conv_busy) begin host_req=1;#1;if(host_ready)$fatal(1,"host access during convolution");host_req=0;end
   @(negedge clk);
  end
  if(conv_error!==expect_error)$fatal(1,"convolution error status");
 endtask
 initial begin
  repeat(2) @(negedge clk);rst=0;
  wr(0,1);wr(1,-2);wr(2,3);wr(3,4);wr(8,2);wr(9,-1);
  run_dma(0,16,4,0);
  rd(16,1);rd(17,-2);rd(18,3);rd(19,4);
  run_conv(16,8,32,4,2,0);
  rd(32,4);rd(33,-7);rd(34,2);
  run_dma(0,1,3,1); // destructive overlap
  run_dma(63,0,2,1); // range overflow
  run_dma(0,1,0,0); // no-op
  run_conv(16,8,16,4,2,1); // output overlaps input
  run_conv(16,8,32,1,2,1); // invalid geometry
  rd(32,4);rd(33,-7);rd(34,2);
  $display("PASS DMA and convolution integration");$finish;
 end
 initial begin #20000;$fatal(1,"timeout");end
endmodule
