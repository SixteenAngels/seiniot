module tb_rv32_minimal;
 logic clk=0,rst=1,req_valid,req_write,req_ready,rsp_valid,rsp_error,rsp_ready,halted,fault;
 logic irq_external=0;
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
 integer tick=0,write_count=0,data_access_count=0,seed=1729,mode,f3,f7,imm_field;
 logic [31:0] va,vb,expected,imm_ext;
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
 function automatic [31:0] store_size(input integer rs2,input integer rs1,input integer offset,input integer f3);
  integer n;
  begin n=offset&4095;store_size=((n>>5)<<25)|(rs2<<20)|(rs1<<15)|(f3<<12)|((n&31)<<7)|'h23;end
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
 function automatic [31:0] regop(input integer rd,input integer rs1,input integer rs2,input integer f3,input integer f7);
  regop=(f7<<25)|(rs2<<20)|(rs1<<15)|(f3<<12)|(rd<<7)|'h33;
 endfunction
 function automatic [31:0] jal(input integer rd,input integer offset);
  integer n;
  begin
   n=offset&'h1fffff;
   jal=(((n>>20)&1)<<31)|(((n>>1)&'h3ff)<<21)|(((n>>11)&1)<<20)|
       (((n>>12)&'hff)<<12)|(rd<<7)|'h6f;
  end
 endfunction
 function automatic [31:0] load_upper(input integer rd,input [31:0] value);
  reg [31:0] upper;
  begin upper=(value+32'h800)>>12;load_upper=(upper<<12)|(rd<<7)|'h37;end
 endfunction

 always @(posedge clk) begin
  if(rst) begin pending<=0;delay_count<=0;response_error<=0;tick<=0;write_count<=0;data_access_count<=0;stalled<=0;end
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
    if(req_addr>=16'h0100) data_access_count<=data_access_count+1;
    response_error<=(req_addr>=512 || (bus_error_at_100 && req_addr==16'h0100));
    if(req_addr<512) response_data<=mem[req_addr[8:2]];else response_data<=0;
    if(req_write && req_addr<512 && !(bus_error_at_100 && req_addr==16'h0100)) begin
     if(req_wstrb==0) $fatal(1,"empty store strobe");
     for(integer k=0;k<4;k=k+1)
      if(req_wstrb[k]) mem[req_addr[8:2]][8*k+:8]<=req_wdata[8*k+:8];
     write_count<=write_count+1;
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

  // Signed and unsigned comparisons, logic, shifts and register arithmetic.
  @(negedge clk);rst=1;
  mem[0]=imm(1,0,-8,0,'h13);mem[1]=imm(2,0,3,0,'h13);mem[2]=imm(21,0,35,0,'h13);
  mem[3]=imm(3,1,-1,2,'h13);mem[4]=imm(4,1,-1,3,'h13);
  mem[5]=imm(5,1,7,4,'h13);mem[6]=imm(6,0,5,6,'h13);
  mem[7]=imm(7,2,3,1,'h13);mem[8]=imm(8,1,1,5,'h13);mem[9]=imm(9,1,'h401,5,'h13);
  mem[10]=regop(10,2,21,1,0);mem[11]=regop(11,1,2,2,0);mem[12]=regop(12,1,2,3,0);
  mem[13]=regop(13,2,6,4,0);mem[14]=regop(14,1,2,5,0);mem[15]=regop(15,1,2,5,'h20);
  mem[16]=regop(16,2,6,6,0);mem[17]=regop(17,2,6,7,0);
  mem[18]=regop(18,2,6,0,0);mem[19]=regop(19,2,6,0,'h20);
  mem[20]=imm(0,0,77,0,'h13);mem[21]=imm(20,0,1,0,'h13);mem[22]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[3]!==1 || dut.regs[4]!==1 || dut.regs[5]!==32'hffffffff ||
     dut.regs[6]!==5 || dut.regs[7]!==24 || dut.regs[8]!==32'h7ffffffc ||
     dut.regs[9]!==32'hfffffffc || dut.regs[10]!==24 || dut.regs[11]!==1 ||
     dut.regs[12]!==0 || dut.regs[13]!==6 || dut.regs[14]!==32'h1fffffff ||
     dut.regs[15]!==32'hffffffff || dut.regs[16]!==7 || dut.regs[17]!==1 ||
     dut.regs[18]!==8 || dut.regs[19]!==32'hfffffffe || dut.regs[20]!==1)
   $fatal(1,"extended integer operation mismatch");

  // Extreme shifts and arithmetic wrap are checked against fixed values.
  @(negedge clk);rst=1;
  mem[0]=imm(1,0,-1,0,'h13);mem[1]=imm(2,0,31,0,'h13);
  mem[2]=regop(3,1,2,5,0);mem[3]=regop(4,1,2,5,'h20);mem[4]=regop(5,1,2,1,0);
  mem[5]=imm(6,1,'h41f,5,'h13);mem[6]=imm(7,1,31,5,'h13);mem[7]=imm(8,1,31,1,'h13);
  mem[8]=32'h800004b7;mem[9]=regop(11,9,9,0,0);mem[10]=regop(12,9,1,0,'h20);
  mem[11]=regop(13,9,0,2,0);mem[12]=regop(14,9,0,3,0);mem[13]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[3]!==1 || dut.regs[4]!==32'hffffffff || dut.regs[5]!==32'h80000000 ||
     dut.regs[6]!==32'hffffffff || dut.regs[7]!==1 || dut.regs[8]!==32'h80000000 ||
     dut.regs[9]!==32'h80000000 || dut.regs[11]!==0 || dut.regs[12]!==32'h80000001 ||
     dut.regs[13]!==1 || dut.regs[14]!==0) $fatal(1,"extreme ALU result mismatch");

  // Deterministic random operands, checked independently in the testbench.
  for(integer t=0;t<100;t=t+1) begin
   @(negedge clk);rst=1;va=$random(seed);vb=$random(seed);mode=t%10;f7=0;
   case(mode)
    0: begin f3=0;expected=va+vb;end
    1: begin f3=0;f7='h20;expected=va-vb;end
    2: begin f3=1;expected=va<<vb[4:0];end
    3: begin f3=2;expected=($signed(va)<$signed(vb))?1:0;end
    4: begin f3=3;expected=(va<vb)?1:0;end
    5: begin f3=4;expected=va^vb;end
    6: begin f3=5;expected=va>>vb[4:0];end
    7: begin f3=5;f7='h20;expected=$signed(va)>>>vb[4:0];end
    8: begin f3=6;expected=va|vb;end
    default: begin f3=7;expected=va&vb;end
   endcase
   mem[0]=load_upper(1,va);mem[1]=imm(1,1,va&4095,0,'h13);
   mem[2]=load_upper(2,vb);mem[3]=imm(2,2,vb&4095,0,'h13);
   mem[4]=regop(3,1,2,f3,f7);mem[5]=32'h00100073;
   restart();wait_stop();
   if(fault || dut.regs[3]!==expected) $fatal(1,"random register ALU case %0d",t);
  end
  for(integer t=0;t<90;t=t+1) begin
   @(negedge clk);rst=1;va=$random(seed);vb=$random(seed);mode=t%9;
   imm_field=vb&4095;imm_ext={{20{imm_field[11]}},imm_field[11:0]};
   case(mode)
    0: begin f3=0;expected=va+imm_ext;end
    1: begin f3=2;expected=($signed(va)<$signed(imm_ext))?1:0;end
    2: begin f3=3;expected=(va<imm_ext)?1:0;end
    3: begin f3=4;expected=va^imm_ext;end
    4: begin f3=6;expected=va|imm_ext;end
    5: begin f3=7;expected=va&imm_ext;end
    6: begin f3=1;imm_field=vb&31;expected=va<<vb[4:0];end
    7: begin f3=5;imm_field=vb&31;expected=va>>vb[4:0];end
    default: begin f3=5;imm_field=(vb&31)|'h400;expected=$signed(va)>>>vb[4:0];end
   endcase
   mem[0]=load_upper(1,va);mem[1]=imm(1,1,va&4095,0,'h13);
   mem[2]=imm(3,1,imm_field,f3,'h13);mem[3]=32'h00100073;
   restart();wait_stop();
   if(fault || dut.regs[3]!==expected) $fatal(1,"random immediate ALU case %0d",t);
  end

  // Little-endian loads, sign extension and selective byte/halfword stores.
  @(negedge clk);rst=1;mem[64]=32'h80ff7f01;
  mem[0]=imm(1,0,'h100,0,'h03);mem[1]=imm(2,0,'h101,0,'h03);
  mem[2]=imm(3,0,'h102,0,'h03);mem[3]=imm(4,0,'h103,0,'h03);
  mem[4]=imm(5,0,'h103,4,'h03);mem[5]=imm(6,0,'h100,1,'h03);
  mem[6]=imm(7,0,'h102,1,'h03);mem[7]=imm(8,0,'h102,5,'h03);
  mem[8]=imm(9,0,'h5a,0,'h13);mem[9]=store_size(9,0,'h101,0);
  mem[10]=imm(10,0,-1,0,'h13);mem[11]=store_size(10,0,'h102,1);
  mem[12]=imm(11,0,'h100,2,'h03);mem[13]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[1]!==1 || dut.regs[2]!==32'h7f || dut.regs[3]!==32'hffffffff ||
     dut.regs[4]!==32'hffffff80 || dut.regs[5]!==32'h80 || dut.regs[6]!==32'h7f01 ||
     dut.regs[7]!==32'hffff80ff || dut.regs[8]!==32'h80ff ||
     dut.regs[11]!==32'hffff5a01 || mem[64]!==32'hffff5a01 || write_count!=2)
   $fatal(1,"byte/halfword load-store mismatch");

  // Six taken branch conditions plus signed and unsigned not-taken cases.
  @(negedge clk);rst=1;
  mem[0]=imm(1,0,-1,0,'h13);mem[1]=imm(2,0,1,0,'h13);mem[2]=imm(3,0,0,0,'h13);
  mem[3]=branch(1,1,8,0);mem[4]=imm(3,3,100,0,'h13);mem[5]=imm(3,3,1,0,'h13);
  mem[6]=branch(1,2,8,1);mem[7]=imm(3,3,100,0,'h13);mem[8]=imm(3,3,1,0,'h13);
  mem[9]=branch(1,2,8,4);mem[10]=imm(3,3,100,0,'h13);mem[11]=imm(3,3,1,0,'h13);
  mem[12]=branch(2,1,8,5);mem[13]=imm(3,3,100,0,'h13);mem[14]=imm(3,3,1,0,'h13);
  mem[15]=branch(2,1,8,6);mem[16]=imm(3,3,100,0,'h13);mem[17]=imm(3,3,1,0,'h13);
  mem[18]=branch(1,2,8,7);mem[19]=imm(3,3,100,0,'h13);mem[20]=imm(3,3,1,0,'h13);
  mem[21]=branch(2,1,8,4);mem[22]=imm(3,3,2,0,'h13);
  mem[23]=branch(1,2,8,6);mem[24]=imm(3,3,4,0,'h13);mem[25]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[3]!==12) $fatal(1,"signed/unsigned branch mismatch");

  // AUIPC, JAL link, JALR bit-zero clearing, and skipped instructions.
  @(negedge clk);rst=1;
  mem[0]=imm(9,0,0,0,'h13);mem[1]=(1<<12)|(1<<7)|'h17;
  mem[2]=jal(5,8);mem[3]=imm(9,0,99,0,'h13);mem[4]=imm(6,0,29,0,'h13);
  mem[5]=imm(7,6,0,0,'h67);mem[6]=imm(9,0,88,0,'h13);
  mem[7]=regop(8,5,7,0,0);mem[8]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[1]!==32'h1004 || dut.regs[5]!==12 || dut.regs[7]!==24 ||
     dut.regs[8]!==36 || dut.regs[9]!==0) $fatal(1,"jump or link mismatch");

  // JALR must use the old source even when it also writes the link there.
  @(negedge clk);rst=1;
  mem[0]=imm(5,0,17,0,'h13);mem[1]=imm(5,5,0,0,'h67);
  mem[2]=32'hffffffff;mem[3]=32'hffffffff;mem[4]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[5]!==8 || pc_debug!==16) $fatal(1,"JALR source/link hazard");

  // A misaligned target is harmless if a conditional branch is not taken.
  @(negedge clk);rst=1;
  mem[0]=imm(1,0,1,0,'h13);mem[1]=branch(0,1,2,0);mem[2]=32'h00100073;
  restart();wait_stop();
  if(fault || pc_debug!==8) $fatal(1,"untaken misaligned branch faulted");

  // A negative JAL offset forms a small loop without writing x0.
  @(negedge clk);rst=1;
  mem[0]=imm(1,0,2,0,'h13);mem[1]=imm(1,1,-1,0,'h13);
  mem[2]=branch(1,0,8,0);mem[3]=jal(0,-8);mem[4]=imm(2,0,5,0,'h13);mem[5]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[1]!==0 || dut.regs[2]!==5) $fatal(1,"backward JAL mismatch");

  // A failed JALR must not write its link register.
  @(negedge clk);rst=1;
  mem[0]=imm(7,0,42,0,'h13);mem[1]=imm(6,0,27,0,'h13);mem[2]=imm(7,6,0,0,'h67);
  restart();wait_stop();
  if(!fault || pc_debug!==8 || dut.regs[7]!==42) $fatal(1,"misaligned JALR did not fault cleanly");
  @(negedge clk);rst=1;
  mem[0]=(16<<12)|(6<<7)|'h37;mem[1]=imm(7,0,42,0,'h13);mem[2]=imm(7,6,0,0,'h67);
  restart();wait_stop();
  if(!fault || pc_debug!==8 || dut.regs[7]!==42) $fatal(1,"out-of-range JALR did not fault cleanly");

  // The single-outstanding fabric orders writes before a following FENCE/read.
  @(negedge clk);rst=1;
  mem[0]=imm(8,0,42,0,'h13);mem[1]=imm(1,0,3,0,'h13);mem[2]=sw(1,0,'h100);
  mem[3]=32'h0ff0000f|(9<<15)|(8<<7);
  mem[4]=imm(2,0,'h100,2,'h03);mem[5]=32'h00100073;
  restart();wait_stop();
  if(fault || dut.regs[2]!==3 || dut.regs[8]!==42 || mem[64]!==3 || write_count!=1)
   $fatal(1,"FENCE ordering or reserved fields failed");

  // Reject reserved shift, ALU, branch and JALR encodings.
  @(negedge clk);rst=1;mem[0]=imm(1,0,'h020,1,'h13);
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"reserved shift accepted");
  @(negedge clk);rst=1;mem[0]=regop(1,0,0,4,'h20);
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"reserved ALU operation accepted");
  @(negedge clk);rst=1;mem[0]=branch(0,0,8,2);
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"reserved branch accepted");
  @(negedge clk);rst=1;mem[0]=imm(1,0,0,1,'h67);
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"reserved JALR accepted");
  @(negedge clk);rst=1;mem[0]=32'h0000100f;
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"unsupported FENCE.I accepted");

  @(negedge clk);rst=1;mem[0]=32'hffffffff;
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"unsupported instruction did not fault");
  @(negedge clk);rst=1;mem[0]=imm(1,0,'h101,0,'h13);mem[1]=imm(2,1,0,2,'h03);
  restart();wait_stop();
  if(!fault || pc_debug!==4 || data_access_count!=0) $fatal(1,"misaligned load did not fault");
  @(negedge clk);rst=1;bus_error_at_100=1;
  mem[0]=imm(1,0,'h100,0,'h13);mem[1]=imm(2,1,0,2,'h03);
  restart();wait_stop();
  if(!fault || pc_debug!==4) $fatal(1,"bus response error did not fault");
  @(negedge clk);rst=1;bus_error_at_100=0;
  mem[0]=imm(1,0,'h101,0,'h13);mem[1]=sw(0,1,0);
  restart();wait_stop();
  if(!fault || pc_debug!==4 || write_count!=0 || data_access_count!=0) $fatal(1,"misaligned store did not fault");
  @(negedge clk);rst=1;
  mem[0]=imm(1,0,'h101,0,'h13);mem[1]=imm(2,1,0,1,'h03);
  restart();wait_stop();
  if(!fault || pc_debug!==4 || data_access_count!=0) $fatal(1,"misaligned halfword load did not fault");
  @(negedge clk);rst=1;
  mem[0]=imm(1,0,'h101,0,'h13);mem[1]=store_size(0,1,0,1);
  restart();wait_stop();
  if(!fault || pc_debug!==4 || write_count!=0 || data_access_count!=0) $fatal(1,"misaligned halfword store did not fault");
  @(negedge clk);rst=1;
  mem[0]=(16<<12)|(1<<7)|'h37;mem[1]=imm(2,1,0,0,'h03);
  restart();wait_stop();
  if(!fault || pc_debug!==4 || data_access_count!=0) $fatal(1,"out-of-range byte load did not fault");
  @(negedge clk);rst=1;bus_error_at_100=1;
  mem[0]=imm(1,0,'h100,0,'h13);mem[1]=store_size(0,1,1,0);
  restart();wait_stop();
  if(!fault || pc_debug!==4 || data_access_count!=1 || write_count!=0)
   $fatal(1,"subword store bus error did not fault");
  @(negedge clk);rst=1;bus_error_at_100=0;mem[0]=imm(2,0,'h100,3,'h03);
  restart();wait_stop();
  if(!fault || pc_debug!==0 || data_access_count!=0) $fatal(1,"reserved load encoding accepted");
  @(negedge clk);rst=1;mem[0]=store_size(0,0,'h100,3);
  restart();wait_stop();
  if(!fault || pc_debug!==0 || data_access_count!=0 || write_count!=0)
   $fatal(1,"reserved store encoding accepted");
  @(negedge clk);rst=1;mem[0]=branch(0,0,2,0);
  restart();wait_stop();
  if(!fault || pc_debug!==0) $fatal(1,"misaligned branch did not fault");
  $display("PASS experimental CPU arithmetic, control flow, stalls and fault handling");$finish;
 end
 initial begin #1000000;$fatal(1,"CPU unit timeout");end
endmodule
