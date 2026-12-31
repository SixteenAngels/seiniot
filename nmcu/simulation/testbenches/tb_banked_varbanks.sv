// Cross-check batched reads for non-power-of-two bank counts and varied alignment.
module tb_banked_varbanks #(parameter BANKS=3, LANES=4);
 localparam AW=$clog2(BANKS*16);
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,npu_start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,x_base=0,w_base=24;
 logic [AW:0] dma_count=0,length=0;
 logic [31:0] host_wdata=0,host_rdata;
 logic signed [31:0] multiplier=1;
 logic [5:0] shift=0;
 logic signed [7:0] zero_point=0,npu_result;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,npu_busy,npu_done,npu_error;
 integer x,w,expected,seed=31201,n;
 banked_dot_subsystem #(.BANKS(BANKS),.DEPTH(16),.LANES(LANES)) dut(.*);
 // The NPU's fixed-latency reads depend on every active bank granting at once
 // and returning the corresponding response on the following cycle.
 logic [BANKS-1:0] expected_responses=0;
 always @(posedge clk) begin
  if(rst || !npu_busy) expected_responses<=0;
  else expected_responses<=dut.req;
 end
 always @(negedge clk) if(!rst && npu_busy) begin
  if((dut.ready & dut.req)!==dut.req || (dut.we & dut.req)!==0)
   $fatal(1,"banks %0d lanes %0d: NPU bank request not granted",BANKS,LANES);
  if((dut.valid & expected_responses)!==expected_responses)
   $fatal(1,"banks %0d lanes %0d: missing synchronous read response",BANKS,LANES);
 end
 task automatic wr(input integer a,input integer v);
  @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
  do @(negedge clk); while(!host_ready);
  host_req=0;host_we=0;
 endtask
 initial begin
  repeat(2) @(negedge clk);rst=0;
  for(integer t=0;t<60;t=t+1) begin
   n=(t%17)+1;length=n;expected=0;multiplier=1;shift=0;zero_point=0;relu=0;
   x_base=(t*3)%8;w_base=24+(t%8);
   for(integer i=0;i<n;i=i+1) begin
    if(t%2==0) begin x=($random(seed)&15)-8;w=($random(seed)&15)-8;end
    else begin x=($random(seed)&255)-128;w=($random(seed)&255)-128;end
    expected=expected+x*w;
    wr(x_base+i,x);wr(w_base+i,w);
   end
   if(expected>127)expected=127; if(expected< -128)expected=-128;
   @(negedge clk);npu_start=1;@(negedge clk);npu_start=0;
   multiplier=0;shift=7;zero_point=12;relu=1;
   while(!npu_done) @(negedge clk);
   if(npu_error || $signed(npu_result)!==expected)
    $fatal(1,"banks %0d lanes %0d case %0d result %0d expected %0d",BANKS,LANES,t,$signed(npu_result),expected);
  end
  $display("PASS %0d banks %0d lanes: 60 signed dot products with varied alignment",BANKS,LANES);
  $finish;
 end
 initial begin #1000000;$fatal(1,"timeout");end
endmodule
