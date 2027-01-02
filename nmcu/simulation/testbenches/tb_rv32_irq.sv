// CPU interrupt, CSR and request-backpressure tests.
module tb_rv32_irq;
 logic clk=0,rst=1,req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready,halted,fault;
 logic [15:0] req_addr;
 logic [31:0] req_wdata,rsp_rdata,pc_debug;
 logic [3:0] req_wstrb;
 logic [31:0] mem[0:127],response_data=0;
 logic pending=0,irq_armed=0,irq_ack=0,hold_target=0,stalled=0;
 logic [1:0] delay_count=0;
 logic saved_write;
 logic [15:0] saved_addr;
 logic [31:0] saved_data;
 logic [3:0] saved_strb;
 integer tick=0;
 wire irq_external=irq_armed && !irq_ack;
 always #5 clk=~clk;
 assign req_ready=!rst && !pending && (tick%3==0) && !(hold_target && req_addr==16'h0020);
 assign rsp_valid=!rst && pending && delay_count==0;
 assign rsp_error=0;
 assign rsp_rdata=response_data;
 rv32_minimal #(.RESET_PC(0)) dut(.*);
 function automatic [31:0] imm(input integer rd,input integer rs1,input integer val);
  imm=((val&4095)<<20)|(rs1<<15)|(rd<<7)|'h13;
 endfunction
 function automatic [31:0] csr(input integer rd,input integer csraddr,input integer src,input integer f3);
  csr=(csraddr<<20)|(src<<15)|(f3<<12)|(rd<<7)|'h73;
 endfunction
 function automatic [31:0] sw(input integer rs2,input integer rs1,input integer offset);
  integer n;
  begin n=offset&4095;sw=((n>>5)<<25)|(rs2<<20)|(rs1<<15)|(2<<12)|((n&31)<<7)|'h23;end
 endfunction
 always @(posedge clk) begin
  if(rst) begin pending<=0;delay_count<=0;tick<=0;stalled<=0;irq_ack<=0;end
  else begin
   tick<=tick+1;
   if(stalled && (!req_valid || req_write!==saved_write || req_addr!==saved_addr ||
      req_wdata!==saved_data || req_wstrb!==saved_strb))
    $fatal(1,"interrupt changed a stalled bus request");
   stalled<=req_valid && !req_ready;
   if(req_valid && !req_ready) begin
    saved_write<=req_write;saved_addr<=req_addr;saved_data<=req_wdata;saved_strb<=req_wstrb;
   end
   if(req_valid && req_ready) begin
    if(req_addr>=512 || req_addr[1:0]!=0) $fatal(1,"invalid CPU bus address");
    pending<=1;delay_count<=2;response_data<=mem[req_addr[8:2]];
    if(req_write) begin
     if(req_addr!=16'h0100 || req_wdata!==1 || req_wstrb!==4'hf)
      $fatal(1,"unexpected interrupt acknowledge write");
     irq_ack<=1;mem[64]<=req_wdata;
    end
   end else if(pending && delay_count!=0) delay_count<=delay_count-1'b1;
   if(rsp_valid && rsp_ready) pending<=0;
  end
 end
 task automatic program_image;
  begin
   for(integer n=0;n<128;n=n+1) mem[n]=0;
   mem[0]=imm(2,0,0);mem[1]=imm(1,0,'h80);mem[2]=csr(0,'h305,1,1);
   mem[3]=32'h000010b7;mem[4]=imm(1,1,-2048);mem[5]=csr(0,'h304,1,1);
   mem[6]=imm(1,0,8);mem[7]=csr(0,'h300,1,1);
   mem[8]=imm(2,2,1);mem[9]=imm(2,2,1);mem[10]=csr(7,'h300,0,2);
   mem[11]=csr(8,'h340,5,5);mem[12]=csr(9,'h340,2,6);
   mem[13]=csr(10,'h340,1,7);mem[14]=csr(11,'h340,0,2);
   mem[15]=csr(12,'h344,0,2);mem[16]=32'h00100073;
   mem[32]=csr(3,'h342,0,2);mem[33]=csr(4,'h341,0,2);mem[34]=csr(5,'h300,0,2);
   mem[35]=imm(6,0,1);mem[36]=sw(6,0,'h100);mem[37]=32'h30200073;
  end
 endtask
 task automatic wait_stop;
  integer cycles;
  begin
   cycles=0;
   while(!halted && cycles<5000) begin @(negedge clk);cycles=cycles+1;end
   if(!halted) $fatal(1,"interrupt CPU test timed out pc=%h",pc_debug);
  end
 endtask
 task automatic check_result(input [31:0] expected_mepc);
  begin
   if(fault || !irq_ack || mem[64]!==1 || dut.regs[2]!==2 || dut.regs[3]!==32'h8000000b ||
      dut.regs[4]!==expected_mepc || dut.regs[5]!==32'h00001880 || dut.regs[7]!==32'h00001888 ||
      dut.regs[8]!==0 || dut.regs[9]!==5 || dut.regs[10]!==7 || dut.regs[11]!==6 || dut.regs[12]!==0)
    $fatal(1,"IRQ/CSR result mismatch fault=%b mepc=%h expected=%h status=%h x2=%h scratch=%h",fault,dut.regs[4],expected_mepc,dut.regs[5],dut.regs[2],dut.regs[11]);
  end
 endtask
 initial begin
  program_image();repeat(3) @(negedge clk);rst=0;
  // Deliver before the next fetch is offered.
  wait(pc_debug==32'h20);@(negedge clk);irq_armed=1;
  wait_stop();check_result(32'h20);
  // Deliver after a fetch has already been offered under backpressure.
  @(negedge clk);rst=1;irq_armed=0;hold_target=1;program_image();
  repeat(3) @(negedge clk);rst=0;
  wait(req_valid && req_addr==16'h20 && !req_ready);@(negedge clk);irq_armed=1;
  repeat(3) @(negedge clk);hold_target=0;
  wait_stop();check_result(32'h24);
  // CSR memory writes return the old mcause value and preserve all 32 bits.
  @(negedge clk);rst=1;irq_armed=0;
  mem[0]=csr(3,'h342,7,5);mem[1]=csr(4,'h342,0,2);
  mem[2]=csr(5,'h342,1,7);mem[3]=csr(6,'h342,8,6);
  mem[4]=csr(7,'h342,0,2);mem[5]=imm(1,0,-1);
  mem[6]=csr(0,'h342,1,1);mem[7]=csr(8,'h342,0,2);mem[8]=32'h00100073;
  repeat(3) @(negedge clk);rst=0;wait_stop();
  if(fault || dut.regs[3]!==0 || dut.regs[4]!==7 || dut.regs[5]!==7 ||
     dut.regs[6]!==6 || dut.regs[7]!==14 || dut.regs[8]!==32'hffffffff)
   $fatal(1,"mcause CSR storage/reset mismatch");
  // Unknown machine CSRs must halt with a fault.
  @(negedge clk);rst=1;irq_armed=0;mem[0]=csr(1,'h999,0,2);
  repeat(3) @(negedge clk);rst=0;wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"unsupported CSR accepted");
  $display("PASS CPU external interrupt entry, MRET, CSR forms, pending and stalled fetch");$finish;
 end
 initial begin #500000;$fatal(1,"CPU IRQ test timeout");end
endmodule
