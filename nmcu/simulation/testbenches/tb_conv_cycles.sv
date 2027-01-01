// Deterministic RTL cycle benchmark. Host setup/readback are not timed.
module tb_conv_cycles #(parameter LANES=4);
 localparam AW=8;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,input_base=0,weight_base=64,output_base=128;
 logic [AW:0] dma_count=0,samples=0,taps=0;
 logic [31:0] host_wdata=0,host_rdata;logic signed [31:0] multiplier=1;
 logic [5:0] shift=0;logic signed [7:0] zero_point=0;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,busy,done,error;
 integer xv[0:31],wv[0:15];integer cycles,expected;
 banked_conv1d #(.BANKS(4),.DEPTH(64),.LANES(LANES)) dut(.*);
 task automatic wr(input integer a,input integer v);
  @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
  do @(negedge clk);while(!host_ready);host_req=0;host_we=0;
 endtask
 task automatic rd(input integer a,input integer v);
  @(negedge clk);host_req=1;host_we=0;host_addr=a;
  do @(negedge clk);while(!host_ready);host_req=0;
  if(!host_valid || $signed(host_rdata)!==v)$fatal(1,"invalid result address=%0d got=%0d want=%0d",a,$signed(host_rdata),v);
 endtask
 task automatic run_case(input integer n,input integer k);
  samples=n;taps=k;
  @(negedge clk);start=1;
  @(negedge clk);start=0;cycles=0;
  while(!done)begin @(negedge clk);cycles=cycles+1;end
  if(error)$fatal(1,"valid benchmark rejected");
  for(integer j=0;j<=n-k;j=j+1)begin
   expected=0;for(integer i=0;i<k;i=i+1)expected=expected+xv[j+i]*wv[i];
   if(expected>127)expected=127;if(expected< -128)expected=-128;
   rd(128+j,expected);
  end
  $display("BENCH,%0d,%0d,%0d,%0d,%0d",LANES,n,k,cycles,n-k+1);
 endtask
 initial begin
  repeat(2)@(negedge clk);rst=0;
  for(integer i=0;i<32;i=i+1)begin xv[i]=(i%5)-2;wr(i,xv[i]);end
  for(integer i=0;i<16;i=i+1)begin wv[i]=(i%3)-1;wr(64+i,wv[i]);end
  run_case(32,3);run_case(32,16);
  $finish;
 end
 initial begin #3000000;$fatal(1,"benchmark timeout");end
endmodule
