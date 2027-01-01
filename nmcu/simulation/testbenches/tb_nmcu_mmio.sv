module tb_nmcu_mmio;
 logic clk=0,rst=1,req_valid=0,req_write=0,rsp_ready=0;
 logic [15:0] req_addr=0;logic [31:0] req_wdata=0,rsp_rdata;
 logic req_ready,rsp_valid,rsp_error,irq;
 logic [31:0] value,saved;logic err,saved_err;
 integer polls;
 always #5 clk=~clk;
 nmcu_mmio #(.BANKS(4),.DEPTH(16),.LANES(4)) dut(.*);
 task automatic transaction(input logic wr,input [15:0] a,input [31:0] data,input integer stalls,output [31:0] rv,output logic er);
  @(negedge clk);req_valid=1;req_write=wr;req_addr=a;req_wdata=data;
  @(posedge clk);while(!req_ready)@(posedge clk);
  @(negedge clk);req_valid=0;
  while(!rsp_valid)@(negedge clk);
  saved=rsp_rdata;saved_err=rsp_error;
  repeat(stalls) begin
   @(negedge clk);
   if(!rsp_valid || rsp_rdata!==saved || rsp_error!==saved_err || req_ready) $fatal(1,"response not held");
  end
  rv=rsp_rdata;er=rsp_error;rsp_ready=1;
  @(negedge clk);rsp_ready=0;
 endtask
 task automatic write_ok(input [15:0] a,input [31:0] data);
  transaction(1,a,data,0,value,err);if(err)$fatal(1,"write rejected address %h",a);
 endtask
 task automatic read_ok(input [15:0] a,input [31:0] want);
  transaction(0,a,0,0,value,err);if(err || value!==want)$fatal(1,"read %h got %h want %h err %b",a,value,want,err);
 endtask
 task automatic poll_flag(input integer bitnum);
  begin
   value=0;polls=0;
   while(!value[bitnum] && polls<500) begin
    transaction(0,16'h0004,0,0,value,err);
    if(err)$fatal(1,"status failed");polls=polls+1;
   end
   if(!value[bitnum])$fatal(1,"completion timeout bit %0d",bitnum);
  end
 endtask
 initial begin
  repeat(3)@(negedge clk);rst=0;
  transaction(0,16'h0000,0,3,value,err);if(err || value!==32'h5345494e)$fatal(1,"identity");
  transaction(0,16'h000c,0,0,value,err);if(!err)$fatal(1,"unmapped register accepted");
  transaction(1,16'h1001,42,0,value,err);if(!err)$fatal(1,"unaligned accepted");
  transaction(0,16'h1100,0,0,value,err);if(!err)$fatal(1,"out-of-range memory accepted");
  transaction(1,16'h0008,3,0,value,err);if(!err)$fatal(1,"simultaneous starts accepted");
  transaction(1,16'h0010,64,0,value,err);if(!err)$fatal(1,"truncated base accepted");
  transaction(1,16'h0028,32'h00000040,0,value,err);if(!err)$fatal(1,"reserved format bit accepted");
  transaction(1,16'h1000,1,3,value,err);if(err)$fatal(1,"stalled memory write rejected");
  write_ok(16'h1004,-2);write_ok(16'h1008,3);write_ok(16'h100c,4);
  write_ok(16'h1020,2);write_ok(16'h1024,-1);
  write_ok(16'h002c,0);write_ok(16'h0030,16);write_ok(16'h0034,4);
  write_ok(16'h0008,2);poll_flag(4);
  if(value[5])$fatal(1,"DMA error");if(!irq)$fatal(1,"DMA completion irq");
  write_ok(16'h0008,8);if(irq)$fatal(1,"DMA completion clear");
  write_ok(16'h0010,16);write_ok(16'h0014,8);write_ok(16'h0018,32);
  write_ok(16'h001c,4);write_ok(16'h0020,2);write_ok(16'h0024,1);write_ok(16'h0028,0);
  write_ok(16'h0008,1);
  transaction(0,16'h1080,0,0,value,err);if(!err)$fatal(1,"host accessed RAM while convolution busy");
  transaction(1,16'h0010,0,0,value,err);if(!err)$fatal(1,"descriptor changed while busy");
  poll_flag(2);if(value[3])$fatal(1,"convolution error");if(!irq)$fatal(1,"convolution completion irq");
  read_ok(16'h1080,4);read_ok(16'h1084,32'hfffffff9);read_ok(16'h1088,2);
  write_ok(16'h0008,4);if(irq)$fatal(1,"convolution completion clear");
  write_ok(16'h002c,63);write_ok(16'h0030,50);write_ok(16'h0034,2);write_ok(16'h0008,2);
  poll_flag(4);if(!value[5] || !irq)$fatal(1,"DMA range error not reported");
  write_ok(16'h0008,8);
  read_ok(16'h0004,0);
  $display("PASS portable MMIO host, DMA, convolution, faults and response backpressure");$finish;
 end
 initial begin #300000;$fatal(1,"timeout");end
endmodule
