module tb_nmcu_soc;
 logic clk=0,rst=1,req_valid=0,req_write=0,rsp_ready=0;
 logic [15:0] req_addr=0;
 logic [31:0] req_wdata=0,rsp_rdata;
 logic [3:0] req_wstrb=4'hf;
 logic req_ready,rsp_valid,rsp_error,timer_irq,npu_irq,soc_irq;
 logic [31:0] value,saved;
 logic err,saved_err;
 integer polls;
 always #5 clk=~clk;
 nmcu_soc #(
  .BANKS(4),.DEPTH(16),.LANES(4),.SYS_RAM_WORDS(16),.BOOT_ROM_WORDS(16),
  .BOOT_ROM_FILE("nmcu/simulation/testbenches/data/v14_boot_test.hex")
 ) dut(.*);

 task automatic transaction(
  input logic wr,input [15:0] a,input [31:0] data,input [3:0] strb,
  input integer stalls,output [31:0] rv,output logic er
 );
  @(negedge clk);
  req_valid=1;req_write=wr;req_addr=a;req_wdata=data;req_wstrb=strb;
  @(posedge clk);while(!req_ready) @(posedge clk);
  // Once accepted, the master may immediately change all request fields.
  @(negedge clk);req_valid=0;req_write=~wr;req_addr=16'hffff;
  req_wdata=~data;req_wstrb=~strb;
  while(!rsp_valid) @(negedge clk);
  saved=rsp_rdata;saved_err=rsp_error;
  repeat(stalls) begin
   @(negedge clk);
   if(!rsp_valid || rsp_rdata!==saved || rsp_error!==saved_err || req_ready)
    $fatal(1,"fabric response changed under backpressure");
  end
  rv=rsp_rdata;er=rsp_error;rsp_ready=1;
  @(negedge clk);rsp_ready=0;
 endtask
 task automatic write_ok(input [15:0] a,input [31:0] data);
  transaction(1,a,data,4'hf,0,value,err);
  if(err) $fatal(1,"write failed at %h",a);
 endtask
 task automatic read_ok(input [15:0] a,input [31:0] want);
  transaction(0,a,0,0,0,value,err);
  if(err || value!==want) $fatal(1,"read %h got %h expected %h err %b",a,value,want,err);
 endtask
 task automatic rejected(input logic wr,input [15:0] a,input [31:0] data,input [3:0] strb);
  transaction(wr,a,data,strb,0,value,err);
  if(!err) $fatal(1,"invalid request accepted at %h",a);
 endtask
 task automatic poll_flag(input integer bitnum);
  begin
   value=0;polls=0;
   while(!value[bitnum] && polls<500) begin
    transaction(0,16'h0004,0,0,0,value,err);
    if(err) $fatal(1,"status failed");
    polls=polls+1;
   end
   if(!value[bitnum]) $fatal(1,"completion timeout bit %0d",bitnum);
  end
 endtask

 initial begin
  repeat(3) @(negedge clk);rst=0;
  transaction(0,16'h0000,0,0,3,value,err);
  if(err || value!==32'h5345494e) $fatal(1,"accelerator ID");
  rejected(0,16'hf100,0,0);
  rejected(0,16'hf00c,0,0);
  rejected(0,16'hf001,0,0);
  rejected(0,16'h000c,0,0);
  rejected(1,16'hf010,1,4'hf);rejected(0,16'hf018,0,0);rejected(0,16'hf011,0,0);
  read_ok(16'hf010,0);read_ok(16'hf014,0);write_ok(16'hf014,3);
  read_ok(16'he000,32'h12345678);read_ok(16'he004,32'h89abcdef);
  read_ok(16'he03c,32'hcafebabe);
  rejected(0,16'he040,0,0);rejected(0,16'he001,0,0);
  rejected(1,16'he000,32'hffffffff,4'hf);
  read_ok(16'he000,32'h12345678);
  write_ok(16'hc000,32'h11223344);
  transaction(1,16'hc000,32'haabbccdd,4'b0101,0,value,err);
  if(err) $fatal(1,"RAM byte write failed");
  read_ok(16'hc000,32'h11bb33dd);
  rejected(1,16'hc001,32'hffffffff,4'hf);
  rejected(0,16'hc040,0,0);
  read_ok(16'hc000,32'h11bb33dd);

  // Timer supports byte writes; a partial write must leave upper bytes alone.
  transaction(1,16'hf008,32'haa000006,4'b0001,0,value,err);
  if(err) $fatal(1,"timer partial write failed");
  read_ok(16'hf008,6);
  write_ok(16'hf004,0);
  write_ok(16'hf000,3);
  write_ok(16'h1000,1);
  rejected(1,16'h1000,99,4'b0001);
  read_ok(16'h1000,1);
  write_ok(16'h1004,-2);write_ok(16'h1008,3);write_ok(16'h100c,4);
  write_ok(16'h1020,2);write_ok(16'h1024,-1);

  // The controller latches and masks the independent timer and NPU sources.
  write_ok(16'h002c,0);write_ok(16'h0030,16);write_ok(16'h0034,4);
  write_ok(16'h0008,2);poll_flag(4);
  if(value[5] || !npu_irq || !timer_irq || !soc_irq) $fatal(1,"DMA or timer interrupt missing");
  read_ok(16'hf010,3);read_ok(16'hf01c,3);
  write_ok(16'h0008,8);
  if(npu_irq || !timer_irq) $fatal(1,"clearing NPU interrupt changed timer interrupt");
  write_ok(16'hf018,2);read_ok(16'hf010,1);
  write_ok(16'hf018,1);read_ok(16'hf010,1);
  write_ok(16'hf000,4);
  if(timer_irq || npu_irq || !soc_irq) $fatal(1,"source or latched interrupt state");
  write_ok(16'hf018,1);read_ok(16'hf010,0);
  if(soc_irq) $fatal(1,"latched interrupt did not clear");

  write_ok(16'h0010,16);write_ok(16'h0014,8);write_ok(16'h0018,32);
  write_ok(16'h001c,4);write_ok(16'h0020,2);write_ok(16'h0024,1);write_ok(16'h0028,0);
  write_ok(16'h0008,1);poll_flag(2);
  if(value[3] || !npu_irq || !soc_irq) $fatal(1,"convolution or combined interrupt failed");
  read_ok(16'h1080,4);read_ok(16'h1084,32'hfffffff9);read_ok(16'h1088,2);
  write_ok(16'h0008,4);
  write_ok(16'hf018,2);
  if(soc_irq) $fatal(1,"convolution interrupt did not clear");
  transaction(0,16'hf008,0,0,3,value,err);
  if(err || value!==6) $fatal(1,"timer response after backpressure");

  // Synchronous reset aborts an accepted request and clears device status.
  @(negedge clk);req_valid=1;req_write=0;req_addr=16'h0000;req_wstrb=0;
  @(posedge clk);while(!req_ready) @(posedge clk);
  @(negedge clk);req_valid=0;rst=1;
  repeat(2) @(negedge clk);rst=0;
  if(rsp_valid || timer_irq || npu_irq || soc_irq) $fatal(1,"fabric reset did not clear state");
  read_ok(16'hf014,0);
  read_ok(16'h0000,32'h5345494e);
  read_ok(16'h1000,1);
  read_ok(16'hc000,32'h11bb33dd);
  read_ok(16'he000,32'h12345678);
  $display("PASS v14 memory, timer/NPU bus, interrupts, DMA, convolution, faults and reset");$finish;
 end
 initial begin #1000000;$fatal(1,"timeout");end
endmodule
