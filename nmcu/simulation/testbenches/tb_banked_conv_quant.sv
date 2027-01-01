module tb_banked_conv_quant;
 localparam AW=6;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,input_base=0,weight_base=20,output_base=40;
 logic [AW:0] dma_count=0,samples=0,taps=0;
 logic [31:0] host_wdata=0,host_rdata;logic signed [31:0] multiplier=1;
 logic [5:0] shift=0;logic signed [7:0] zero_point=0;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,busy,done,error;
 integer xv[0:11],wv[0:8];integer seed=12023,n,k,expected,mul,sh,zp_saved,act,divisor;
 banked_conv1d #(.BANKS(4),.DEPTH(16)) dut(.*);
 task automatic wr(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
 do @(negedge clk); while(!host_ready);host_req=0;host_we=0;
 endtask
 task automatic rd(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=0;host_addr=a;
 do @(negedge clk); while(!host_ready);host_req=0;
 if(!host_valid || $signed(host_rdata)!==v)$fatal(1,"address %0d actual %0d expected %0d",a,$signed(host_rdata),v);
 endtask
 initial begin
 repeat(2) @(negedge clk);rst=0;
 for(integer t=0;t<40;t=t+1) begin
  n=4+(t%9);k=1+(t%9);if(k>n)k=n;
  samples=n;taps=k;act=t%2;relu=act;zp_saved=(t%7)-3;zero_point=zp_saved;mul=($random(seed)&31)-16;sh=$random(seed)&7;multiplier=mul;shift=sh;
  for(integer i=0;i<n;i=i+1) begin xv[i]=($random(seed)&15)-8;wr(i,xv[i]);end
  for(integer i=0;i<k;i=i+1) begin wv[i]=($random(seed)&15)-8;wr(20+i,wv[i]);end
  @(negedge clk);start=1;@(negedge clk);start=0;multiplier=0;shift=0;zero_point=0;relu=0;
  while(!done) begin
   if(busy) begin host_req=1;#1;if(host_ready)$fatal(1,"host was allowed during operation");host_req=0;end
   @(negedge clk);
  end
  if(error)$fatal(1,"valid operation rejected");
  for(integer j=0;j<=n-k;j=j+1) begin
   expected=0;for(integer q=0;q<k;q=q+1)expected=expected+xv[j+q]*wv[q];
   expected=expected*mul;divisor=1<<sh;
   if(expected<0 && expected%divisor!=0)expected=(expected/divisor)-1;else expected=expected/divisor;
   expected=expected+zp_saved;
   if(act && expected<zp_saved)expected=zp_saved;
   if(expected>127)expected=127;if(expected< -128)expected=-128;
   rd(40+j,expected);
  end
 end
 samples=0;taps=1;
 @(negedge clk);start=1;@(negedge clk);start=0;
 while(!done) @(negedge clk);
  if(!error)$fatal(1,"zero samples accepted");
 $display("PASS 40 randomized convolution quantization cases");$finish;
 end
 initial begin #2000000;$fatal(1,"timeout");end
endmodule

