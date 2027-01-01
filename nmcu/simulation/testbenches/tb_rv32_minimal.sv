module tb_rv32_minimal;
 logic clk=0,rst=1,req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready,halted,fault;
 logic [15:0] req_addr;
 logic [31:0] req_wdata,rsp_rdata,pc_debug;
 logic [3:0] req_wstrb;
 logic [31:0] mem[0:127],response_data=0;
 logic pending=0,response_error=0,bus_error_at_100=0,stalled=0;
 logic [1:0] delay_count=0;
 logic saved_write;
 logic [15:0] saved_addr;
 logic [31:0] saved_data;
 logic [3:0] saved_strb;
 integer tick=0,write_count=0;
 always #5 clk=~clk;
 assign req_ready=!rst && !pending && (tick%3==0);
 assign rsp_valid=!rst && pending && delay_count==0;
 assign rsp_error=response_error;
 assign rsp_rdata=response_data;
 rv32_minimal #(.RESET_PC(0)) dut(.*);

 function automatic [31:0] imm(input integer rd,input integer rs1,input integer val,input integer f3,input integer op);
  imm=((val&4095)<<20)|(rs1<<15)|(f3<<12)|(rd<<7)|op;
 endfunction
 function automatic [31:0] sw(input integer rs2,input integer rs1,input integer offset);
  integer n;
  begin n=offset&4095;sw=((n>>5)<<25)|(rs2<<20)|(rs1<<15)|(2<<12)|((n&31)<<7)|'h23;end
 endfunction
 function automatic [31:0] branch(input integer rs1,input integer rs2,input integer offset,input integer f3);
  integer n;
  begin
   n=offset&8191;
   branch=(((n>>12)&1)<<31)|(((n>>5)&63)<<25)|(rs2<<20)|(rs1<<15)|(f3<<12)|
          (((n>>1)&15)<<8)|(((n>>11)&1)<<7)|'h63;
  end
 endfunction
 function automatic [31:0] arith(input integer rd,input integer rs1,input integer rs2,input integer sub);
  arith=(sub<<30)|(rs2<<20)|(rs1<<15)|(rd<<7)|'h33;
 endfunction

 always @(posedge clk) begin
  if(rst) begin pending<=0;delay_count<=0;response_error<=0;tick<=0;write_count<=0;stalled<=0;end
  else begin
   tick<=tick+1;
   if(stalled && (!req_valid || req_write!==saved_write || req_addr!==saved_addr ||
      req_wdata!==saved_data || req_wstrb!==saved_strb))
    $fatal(1,"CPU changed a stalled bus request");
   stalled<=req_valid && !req_ready;
   if(req_valid && !req_ready) begin
    saved_write<=req_write;saved_addr<=req_addr;saved_data<=req_wdata;saved_strb<=req_wstrb;
   end
   if(req_valid && req_addr[1:0]!=0) $fatal(1,"CPU issued an unaligned access");
   if(req_valid && req_ready) begin
    pending<=1;delay_count<=2;
    response_error<=(req_addr>=512 || (bus_error_at_100 && req_addr==16'h0100));
    if(req_addr<512) response_data<=mem[req_addr[8:2]];else response_data<=0;
    if(req_write && req_addr<512 && !(bus_error_at_100 && req_addr==16'h0100)) begin
     if(req_wstrb!==4'hf) $fatal(1,"unexpected store strobe");
     mem[req_addr[8:2]]<=req_wdata;write_count<=write_count+1;
    end
   end else if(pending && delay_count!=0) delay_count<=delay_count-1'b1;
   if(rsp_valid && rsp_ready) pending<=0;
  end
 end
 task automatic wait_stop;
  integer cycles;
  begin
   cycles=0;
   while(!halted && cycles<10000) begin @(negedge clk);cycles=cycles+1;end
   if(!halted) $fatal(1,"CPU test timed out");
  end
 endtask
 task automatic restart;
  begin repeat(3) @(negedge clk);rst=0;end
 endtask
 initial begin
  // Arithmetic, x0, word memory, taken/not-taken branches and stalled bus.
  mem[0]=imm(1,0,3,0,'h13);
  mem[1]=sw(1,0,'h100);
  mem[2]=imm(2,0,'h100,2,'h03);
  mem[3]=imm(3,2,1,7,'h13);
  mem[4]=branch(3,0,8,0);
  mem[5]=imm(4,0,7,0,'h13);
  mem[6]=branch(3,0,8,1);
  mem[7]=imm(4,0,99,0,'h13);
  mem[8]=arith(6,4,2,0);
  mem[9]=arith(7,6,2,1);
  mem[10]=sw(7,0,'h104);
  mem[11]=imm(0,0,55,0,'h13);
  mem[12]=imm(8,0,1,0,'h13);
  mem[13]=sw(8,0,'h108);
  mem[14]=32'h00100073;
  restart();wait_stop();
  if(fault || mem[64]!==3 || mem[65]!==7 || mem[66]!==1 || write_count!=3 ||
     dut.regs[4]!==7 || dut.regs[6]!==10 || dut.regs[7]!==7 || dut.regs[8]!==1)
   $fatal(1,"CPU arithmetic, branching or memory error");
  @(negedge clk);rst=1;mem[0]=32'hffffffff;
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"unsupported instruction did not fault");
  @(negedge clk);rst=1;mem[0]=imm(1,0,1,0,'h13);mem[1]=imm(2,1,0,2,'h03);
  restart();wait_stop();
  if(!fault || pc_debug!==4) $fatal(1,"misaligned load did not fault");
  @(negedge clk);rst=1;bus_error_at_100=1;
  mem[0]=imm(1,0,'h100,0,'h13);mem[1]=imm(2,1,0,2,'h03);
  restart();wait_stop();
  if(!fault || pc_debug!==4) $fatal(1,"bus response error did not fault");
  @(negedge clk);rst=1;bus_error_at_100=0;
  mem[0]=imm(1,0,1,0,'h13);mem[1]=sw(0,1,0);
  restart();wait_stop();
  if(!fault || pc_debug!==4 || write_count!=0) $fatal(1,"misaligned store did not fault");
  @(negedge clk);rst=1;mem[0]=branch(0,0,2,0);
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"misaligned branch did not fault");
  $display("PASS experimental CPU subset, stalled requests and fault handling");$finish;
 end
 initial begin #1000000;$fatal(1,"CPU unit timeout");end
endmodule
