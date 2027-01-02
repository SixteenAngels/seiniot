// Experimental educational RV32I subset, not an ISA-compliant processor.
// Unsupported instructions, bus errors and misaligned accesses halt with fault.
module rv32_minimal #(parameter [31:0] RESET_PC=32'h0000e000)(
 input logic clk,rst,
 input logic irq_external,
 output logic req_valid,req_write,
 output logic [15:0] req_addr,
 output logic [31:0] req_wdata,
 output logic [3:0] req_wstrb,
 input logic req_ready,
 input logic rsp_valid,rsp_error,
 input logic [31:0] rsp_rdata,
 output logic rsp_ready,
 output logic halted,fault,
 output logic [31:0] pc_debug
);
 typedef enum logic [4:0] {INIT_MCAUSE,FETCH_CHECK,FETCH_REQ,FETCH_RSP,READ_A,READ_B,EXECUTE,ALU_EXEC,CSR_WRITE,WRITEBACK,BRANCH_CHECK,JUMP_CHECK,MEM_VALIDATE,MEM_REQ,MEM_RSP,LOAD_EXTRACT,STOPPED} state_t;
 state_t state;
 // Two internal slots share the register memory; padding supplies the full
 // six-bit address range for synthesis. Only entries 0..33 are accessed.
 logic [31:0] pc,instruction,regs [0:63];
 logic [31:0] addr_q;
 logic [31:0] branch_target_q;
 logic branch_taken_q;
 logic [31:0] mem_data;
 logic [31:0] mem_wdata_q,load_data_q;
 logic mem_write;
 logic [2:0] mem_funct3;
 logic [3:0] mem_wstrb_q;
 logic [4:0] load_rd;
 logic mstatus_mie,mstatus_mpie,mie_meie;
 logic [13:0] mtvec_word,mepc_word;
 logic [5:0] rf_read_b_addr,rf_write_addr;
 logic [31:0] rf_write_data;
 logic rf_write_enable;
 wire [4:0] rd=instruction[11:7],rs1=instruction[19:15],rs2=instruction[24:20];
 logic [31:0] read_a,read_b,writeback_data;
 logic [4:0] writeback_rd;
 wire [31:0] a=(rs1==0)?32'b0:read_a;
 wire [31:0] b=(rs2==0)?32'b0:read_b;
 wire [31:0] imm_i={{20{instruction[31]}},instruction[31:20]};
 wire [31:0] imm_s={{20{instruction[31]}},instruction[31:25],instruction[11:7]};
 wire [31:0] imm_b={{19{instruction[31]}},instruction[31],instruction[7],instruction[30:25],instruction[11:8],1'b0};
 wire [31:0] imm_u={instruction[31:12],12'b0};
 wire [31:0] imm_j={{11{instruction[31]}},instruction[31],instruction[19:12],instruction[20],instruction[30:21],1'b0};
 wire [31:0] load_addr=a+imm_i,store_addr=a+imm_s,branch_target=pc+imm_b;
 wire invalid_alignment=((mem_funct3[1:0]==2'b01) && addr_q[0]) ||
                        ((mem_funct3[1:0]==2'b10) && (addr_q[1:0]!=0));
 wire [31:0] load_shifted=load_data_q>>{addr_q[1:0],3'b000};
 logic [31:0] alu_a_q,alu_b_q,alu_result;
 logic [2:0] alu_f3_q;
 logic alu_sub_q,alu_arith_q,alu_valid,branch_valid,branch_condition;
 logic csr_valid,csr_write;
 logic [31:0] csr_old,csr_operand,csr_new;
 wire take_irq=irq_external && mstatus_mie && mie_meie;
 wire alu_is_reg=instruction[5];
 wire [31:0] alu_operand=alu_is_reg?b:imm_i;
 wire [31:0] add_operand=alu_b_q^{32{alu_sub_q}};
 wire [31:0] add_result=alu_a_q+add_operand+{{31{1'b0}},alu_sub_q};
 wire unsigned_less=(alu_a_q<alu_b_q);
 wire signed_less=(alu_a_q[31]!=alu_b_q[31])?alu_a_q[31]:unsigned_less;
 wire shift_left=(alu_f3_q==3'b001);
 wire [31:0] reverse_a,shift_input,shift_low,reverse_shift;
 wire signed [32:0] shift_extended;
 wire [32:0] shifted;
 for(genvar k=0;k<32;k=k+1) begin: shift_bits
  assign reverse_a[k]=alu_a_q[31-k];
  assign reverse_shift[k]=shift_low[31-k];
 end
 assign shift_input=shift_left?reverse_a:alu_a_q;
 assign shift_extended={(!shift_left && alu_arith_q && shift_input[31]),shift_input};
 assign shifted=shift_extended>>>alu_b_q[4:0];
 assign shift_low=shifted[31:0];
 assign pc_debug=pc;
 assign halted=(state==STOPPED);
 assign rsp_ready=(state==FETCH_RSP || state==MEM_RSP);
 // Minimal machine-mode CSRs. Only the listed fields are implemented.
 always_comb begin
  csr_valid=1;csr_old=0;
  case(instruction[31:20])
   12'h300: csr_old=32'h00001800|({31'b0,mstatus_mpie}<<7)|({31'b0,mstatus_mie}<<3);
   12'h304: csr_old={20'b0,mie_meie,11'b0};
   12'h305: csr_old={16'b0,mtvec_word,2'b0};
   12'h340: csr_old=read_b;
   12'h341: csr_old={16'b0,mepc_word,2'b0};
   12'h342: csr_old=read_b;
   12'h344: csr_old={20'b0,irq_external,11'b0};
   default: csr_valid=0;
  endcase
  csr_operand=instruction[14]?{27'b0,rs1}:a;
  csr_write=0;csr_new=csr_old;
  case(instruction[14:12])
   3'b001,3'b101: begin csr_write=1;csr_new=csr_operand;end
   3'b010,3'b110: begin csr_write=(rs1!=0);csr_new=csr_old|csr_operand;end
   3'b011,3'b111: begin csr_write=(rs1!=0);csr_new=csr_old&~csr_operand;end
   default: csr_valid=0;
  endcase
 end
 // Validate the instruction before latching operands into the shared ALU.
 always_comb begin
  alu_valid=1;
  if(alu_is_reg) begin
   case(instruction[14:12])
    3'b000,3'b101: if(instruction[31:25]!=7'b0000000 && instruction[31:25]!=7'b0100000) alu_valid=0;
    default: if(instruction[31:25]!=7'b0000000) alu_valid=0;
   endcase
  end else begin
   case(instruction[14:12])
    3'b001: if(instruction[31:25]!=7'b0000000) alu_valid=0;
    3'b101: if(instruction[31:25]!=7'b0000000 && instruction[31:25]!=7'b0100000) alu_valid=0;
    default: ;
   endcase
  end
 end
 // One ALU and one bidirectional shifter serve immediate and register forms.
 always_comb begin
  alu_result=0;
  case(alu_f3_q)
   3'b000: alu_result=add_result;
   3'b001: alu_result=reverse_shift;
   3'b010: alu_result=signed_less?32'd1:32'd0;
   3'b011: alu_result=unsigned_less?32'd1:32'd0;
   3'b100: alu_result=alu_a_q^alu_b_q;
   3'b101: alu_result=shift_low;
   3'b110: alu_result=alu_a_q|alu_b_q;
   3'b111: alu_result=alu_a_q&alu_b_q;
   default: ;
  endcase
 end
 always_comb begin
  branch_valid=1;branch_condition=0;
  case(instruction[14:12])
   3'b000: branch_condition=(a==b);
   3'b001: branch_condition=(a!=b);
   3'b100: branch_condition=($signed(a)<$signed(b));
   3'b101: branch_condition=($signed(a)>=$signed(b));
   3'b110: branch_condition=(a<b);
   3'b111: branch_condition=(a>=b);
   default: branch_valid=0;
  endcase
 end
 // Reads and writes share an inferred synchronous memory. The reset cycle
 // initializes mscratch and INIT_MCAUSE initializes mcause on the next cycle.
 // x0 reads as zero; the other general registers are unspecified after reset.
 always_comb begin
  rf_read_b_addr={1'b0,rs2};
  if(instruction[6:0]==7'b1110011 && instruction[31:20]==12'h340) rf_read_b_addr=6'd32;
  else if(instruction[6:0]==7'b1110011 && instruction[31:20]==12'h342) rf_read_b_addr=6'd33;
  rf_write_enable=0;rf_write_addr=0;rf_write_data=0;
  if(rst) begin rf_write_enable=1;rf_write_addr=6'd32;end
  else if(state==INIT_MCAUSE) begin rf_write_enable=1;rf_write_addr=6'd33;end
  else if(state==FETCH_CHECK && pc[31:16]==0 && pc[1:0]==0 && take_irq) begin
   rf_write_enable=1;rf_write_addr=6'd33;rf_write_data=32'h8000000b;
  end else if(state==CSR_WRITE) begin
   rf_write_enable=1;rf_write_addr=(instruction[31:20]==12'h340)?6'd32:6'd33;rf_write_data=csr_new;
  end else if(state==WRITEBACK && writeback_rd!=0) begin
   rf_write_enable=1;rf_write_addr={1'b0,writeback_rd};rf_write_data=writeback_data;
  end
 end
 always_ff @(posedge clk) begin
  if(!rst && state==READ_A) read_a<=regs[{1'b0,rs1}];
  if(!rst && state==READ_B) read_b<=regs[rf_read_b_addr];
  if(rf_write_enable) regs[rf_write_addr]<=rf_write_data;
 end
 always_comb begin
  req_valid=0;req_write=0;req_addr=0;req_wdata=0;req_wstrb=0;
  if(state==FETCH_REQ) begin
   req_valid=1;req_addr=pc[15:0];
  end else if(state==MEM_REQ) begin
   req_valid=1;req_write=mem_write;req_addr={addr_q[15:2],2'b00};req_wdata=mem_wdata_q;
   req_wstrb=mem_write?mem_wstrb_q:4'h0;
  end
 end
 always_ff @(posedge clk) begin
  if(rst) begin
   state<=INIT_MCAUSE;pc<=RESET_PC;instruction<=0;fault<=0;
   addr_q<=0;branch_target_q<=0;branch_taken_q<=0;mem_data<=0;mem_wdata_q<=0;load_data_q<=0;
   mem_write<=0;mem_funct3<=0;mem_wstrb_q<=0;load_rd<=0;writeback_rd<=0;writeback_data<=0;
   alu_a_q<=0;alu_b_q<=0;alu_f3_q<=0;alu_sub_q<=0;alu_arith_q<=0;
   mstatus_mie<=0;mstatus_mpie<=0;mie_meie<=0;mtvec_word<=0;mepc_word<=0;
  end else case(state)
   INIT_MCAUSE: state<=FETCH_CHECK;
   // Check interrupts before offering a fetch. Once offered, the request stays
   // asserted through backpressure even if an interrupt arrives meanwhile.
   FETCH_CHECK: begin
    if(pc[31:16]!=0 || pc[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else if(take_irq) begin
     mepc_word<=pc[15:2];
     mstatus_mpie<=mstatus_mie;mstatus_mie<=0;
     pc<={16'b0,mtvec_word,2'b0};state<=FETCH_CHECK;
    end
    else state<=FETCH_REQ;
   end
   FETCH_REQ: if(req_ready) state<=FETCH_RSP;
   FETCH_RSP: if(rsp_valid) begin
    if(rsp_error) begin fault<=1;state<=STOPPED;end
    else begin instruction<=rsp_rdata;state<=READ_A;end
   end
   READ_A: state<=READ_B;
   READ_B: state<=EXECUTE;
   EXECUTE: case(instruction[6:0])
    7'b0110111: begin // LUI
     writeback_rd<=rd;writeback_data<=imm_u;
     pc<=pc+4;state<=WRITEBACK;
    end
    7'b0010111: begin // AUIPC
     writeback_rd<=rd;writeback_data<=pc+imm_u;pc<=pc+4;state<=WRITEBACK;
    end
    7'b0010011,7'b0110011: if(!alu_valid) begin fault<=1;state<=STOPPED;end
     else begin
      writeback_rd<=rd;alu_a_q<=a;alu_b_q<=alu_operand;alu_f3_q<=instruction[14:12];
      alu_sub_q<=alu_is_reg && instruction[30];alu_arith_q<=instruction[30];
      pc<=pc+4;state<=ALU_EXEC;
     end
    7'b1101111: begin // JAL
     branch_target_q<=pc+imm_j;writeback_rd<=rd;writeback_data<=pc+4;state<=JUMP_CHECK;
    end
    7'b1100111: begin // JALR clears bit zero, then checks word alignment.
     if(instruction[14:12]!=3'b000) begin fault<=1;state<=STOPPED;end
     else begin
      branch_target_q<=(a+imm_i)&32'hfffffffe;writeback_rd<=rd;writeback_data<=pc+4;state<=JUMP_CHECK;
     end
    end
    7'b0000011: begin // LB, LH, LW, LBU, LHU
     if(instruction[14:12]!=3'b000 && instruction[14:12]!=3'b001 &&
        instruction[14:12]!=3'b010 && instruction[14:12]!=3'b100 && instruction[14:12]!=3'b101) begin
      fault<=1;state<=STOPPED;
     end else begin
      addr_q<=load_addr;mem_data<=0;mem_write<=0;mem_funct3<=instruction[14:12];load_rd<=rd;state<=MEM_VALIDATE;
     end
    end
    7'b0100011: begin // SB, SH, SW
     if(instruction[14:12]!=3'b000 && instruction[14:12]!=3'b001 && instruction[14:12]!=3'b010) begin
      fault<=1;state<=STOPPED;
     end else begin
      addr_q<=store_addr;mem_data<=b;mem_write<=1;mem_funct3<=instruction[14:12];load_rd<=0;state<=MEM_VALIDATE;
     end
    end
    7'b1100011: begin // Conditional branches
     if(!branch_valid) begin
      fault<=1;state<=STOPPED;
     end else begin
      branch_target_q<=branch_target;
      branch_taken_q<=branch_condition;
      state<=BRANCH_CHECK;
     end
    end
    7'b0001111: begin // FENCE: this master has no outstanding or buffered access here.
     if(instruction[14:12]!=3'b000) begin fault<=1;state<=STOPPED;end
     else begin pc<=pc+4;state<=FETCH_CHECK;end
    end
    7'b1110011: begin
     if(instruction==32'h00100073) state<=STOPPED; // Debug EBREAK halt.
     else if(instruction==32'h30200073) begin // MRET
      pc<={16'b0,mepc_word,2'b0};mstatus_mie<=mstatus_mpie;mstatus_mpie<=1;
      state<=FETCH_CHECK;
     end else if(!csr_valid) begin fault<=1;state<=STOPPED;end
     else begin
      writeback_rd<=rd;writeback_data<=csr_old;pc<=pc+4;
      if(csr_write && (instruction[31:20]==12'h340 || instruction[31:20]==12'h342)) state<=CSR_WRITE;
      else state<=WRITEBACK;
      if(csr_write) case(instruction[31:20])
       12'h300: begin mstatus_mie<=csr_new[3];mstatus_mpie<=csr_new[7];end
       12'h304: mie_meie<=csr_new[11];
       12'h305: mtvec_word<=csr_new[15:2]; // Direct mode, 16-bit address map.
       12'h340: ; // Written in CSR_WRITE through the shared register memory.
       12'h341: mepc_word<=csr_new[15:2];
       12'h342: ;
       12'h344: ; // External pending is read-only.
       default: ;
      endcase
     end
    end
    default: begin fault<=1;state<=STOPPED;end
   endcase
   ALU_EXEC: begin writeback_data<=alu_result;state<=WRITEBACK;end
   CSR_WRITE: state<=WRITEBACK;
   WRITEBACK: state<=FETCH_CHECK;
   BRANCH_CHECK: if(branch_taken_q) begin
    if(branch_target_q[31:16]!=0 || branch_target_q[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else begin pc<=branch_target_q;state<=FETCH_CHECK;end
   end else begin pc<=pc+4;state<=FETCH_CHECK;end
   JUMP_CHECK: if(branch_target_q[31:16]!=0 || branch_target_q[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else begin pc<=branch_target_q;state<=WRITEBACK;end
   MEM_VALIDATE: if(addr_q[31:16]!=0 || invalid_alignment) begin fault<=1;state<=STOPPED;end
    else begin
     mem_wdata_q<=mem_data<<{addr_q[1:0],3'b000};
     case(mem_funct3[1:0])
      2'b00: mem_wstrb_q<=4'b0001<<addr_q[1:0];
      2'b01: mem_wstrb_q<=4'b0011<<addr_q[1:0];
      default: mem_wstrb_q<=4'b1111;
     endcase
     state<=MEM_REQ;
    end
   MEM_REQ: if(req_ready) state<=MEM_RSP;
   MEM_RSP: if(rsp_valid) begin
    if(rsp_error) begin fault<=1;state<=STOPPED;end
    else begin
     if(!mem_write) begin load_data_q<=rsp_rdata;state<=LOAD_EXTRACT;end
     else begin pc<=pc+4;state<=FETCH_CHECK;end
    end
   end
   LOAD_EXTRACT: begin
    writeback_rd<=load_rd;
    case(mem_funct3)
     3'b000: writeback_data<={{24{load_shifted[7]}},load_shifted[7:0]};
     3'b001: writeback_data<={{16{load_shifted[15]}},load_shifted[15:0]};
     3'b010: writeback_data<=load_shifted;
     3'b100: writeback_data<={24'b0,load_shifted[7:0]};
     3'b101: writeback_data<={16'b0,load_shifted[15:0]};
     default: writeback_data<=0;
    endcase
    pc<=pc+4;state<=WRITEBACK;
   end
   STOPPED: state<=STOPPED;
   default: begin fault<=1;state<=STOPPED;end
  endcase
 end
endmodule
