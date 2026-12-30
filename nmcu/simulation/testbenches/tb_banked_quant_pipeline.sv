module tb_banked_quant_pipeline;
 localparam AW=6;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,npu_start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,x_base=0,w_base=24;
 logic [AW:0] dma_count=0,length=0;
 logic [31:0] host_wdata=0,host_rdata;
 logic signed [31:0] multiplier=1;
 logic [5:0] shift=0;logic signed [7:0] zero_point=0,npu_result;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,npu_busy,npu_done,npu_error;
 integer x,w,acc,expected,seed=842915,n,m,s,z,act,divisor;
 banked_dot_subsystem #(.BANKS(4),.DEPTH(16),.LANES(4)) dut(.*);
 task automatic wr(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
 do @(negedge clk); while(!host_ready);host_req=0;host_we=0;
 endtask
 initial begin
 repeat(2) @(negedge clk);rst=0;
 for(integer t=0;t<80;t=t+1) begin
  n=(t%17)+1;length=n;acc=0;
  m=($random(seed)&63)-32;s=$random(seed)&7;z=($random(seed)&15)-8;act=t%2;
  multiplier=m;shift=s;zero_point=z;relu=act;
  for(integer i=0;i<n;i=i+1) begin
   x=($random(seed)&15)-8;w=($random(seed)&15)-8;acc=acc+x*w;
   wr(i,x);wr(24+i,w);
  end
  expected=acc*m;divisor=1<<s;
  if(expected<0 && expected%divisor!=0)expected=(expected/divisor)-1;
  else expected=expected/divisor;
  expected=expected+z;
  if(act && expected<z)expected=z;
  if(expected>127)expected=127;if(expected< -128)expected=-128;
  @(negedge clk);npu_start=1;@(negedge clk);npu_start=0;
  multiplier=0;shift=0;zero_point=0;relu=0;
  while(!npu_done) @(negedge clk);
  if(npu_error || $signed(npu_result)!==expected) $fatal(1,"case %0d got %0d expected %0d",t,$signed(npu_result),expected);
 end
 $display("PASS 80 pipelined banked quantization cases");$finish;
 end
 initial begin #1500000;$fatal(1,"timeout");end
endmodule
