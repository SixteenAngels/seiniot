// Experimental educational RV32I subset, not an ISA-compliant processor.
// Unsupported instructions, bus errors and misaligned accesses halt with fault.
module rv32_minimal #(parameter [31:0] RESET_PC=32'h0000e000)(
 input logic clk,rst,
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
 typedef enum logic [3:0] {FETCH_REQ,FETCH_RSP,READ_A,READ_B,EXECUTE,WRITEBACK,BRANCH_CHECK,JUMP_CHECK,MEM_VALIDATE,MEM_REQ,MEM_RSP,STOPPED} state_t;
 state_t state;
 logic [31:0] pc,instruction,regs [0:31];
 logic [31:0] addr_q;
 logic [31:0] branch_target_q;
 logic branch_taken_q;
 logic [31:0] mem_data;
 logic mem_write;
 logic [4:0] load_rd;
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
 logic [31:0] imm_result,reg_result;
 logic imm_valid,reg_valid,branch_valid,branch_condition;
 assign pc_debug=pc;
 assign halted=(state==STOPPED);
 assign rsp_ready=(state==FETCH_RSP || state==MEM_RSP);
 always_comb begin
  imm_result=0;imm_valid=1;
  case(instruction[14:12])
   3'b000: imm_result=a+imm_i;
   3'b010: imm_result=($signed(a)<$signed(imm_i))?32'd1:32'd0;
   3'b011: imm_result=(a<imm_i)?32'd1:32'd0;
   3'b100: imm_result=a^imm_i;
   3'b110: imm_result=a|imm_i;
   3'b111: imm_result=a&imm_i;
   3'b001: if(instruction[31:25]==7'b0000000) imm_result=a<<instruction[24:20];
    else imm_valid=0;
   3'b101: case(instruction[31:25])
    7'b0000000: imm_result=a>>instruction[24:20];
    7'b0100000: imm_result=$signed(a)>>>instruction[24:20];
    default: imm_valid=0;
   endcase
   default: imm_valid=0;
  endcase
 end
 always_comb begin
  reg_result=0;reg_valid=1;
  case(instruction[14:12])
   3'b000: case(instruction[31:25])
    7'b0000000: reg_result=a+b;
    7'b0100000: reg_result=a-b;
    default: reg_valid=0;
   endcase
   3'b001: if(instruction[31:25]==0) reg_result=a<<b[4:0];else reg_valid=0;
   3'b010: if(instruction[31:25]==0) reg_result=($signed(a)<$signed(b))?32'd1:32'd0;else reg_valid=0;
   3'b011: if(instruction[31:25]==0) reg_result=(a<b)?32'd1:32'd0;else reg_valid=0;
   3'b100: if(instruction[31:25]==0) reg_result=a^b;else reg_valid=0;
   3'b101: case(instruction[31:25])
    7'b0000000: reg_result=a>>b[4:0];
    7'b0100000: reg_result=$signed(a)>>>b[4:0];
    default: reg_valid=0;
   endcase
   3'b110: if(instruction[31:25]==0) reg_result=a|b;else reg_valid=0;
   3'b111: if(instruction[31:25]==0) reg_result=a&b;else reg_valid=0;
   default: reg_valid=0;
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
 // Synchronous register reads and a registered writeback allow a target tool
 // to infer memory. General registers are unspecified after reset; x0 reads 0.
 always_ff @(posedge clk) begin
  if(!rst && state==READ_A) read_a<=regs[rs1];
  if(!rst && state==READ_B) read_b<=regs[rs2];
  if(!rst && state==WRITEBACK && writeback_rd!=0) regs[writeback_rd]<=writeback_data;
 end
 always_comb begin
  req_valid=0;req_write=0;req_addr=0;req_wdata=0;req_wstrb=0;
  if(state==FETCH_REQ && pc[31:16]==0 && pc[1:0]==0) begin
   req_valid=1;req_addr=pc[15:0];
  end else if(state==MEM_REQ) begin
   req_valid=1;req_write=mem_write;req_addr=addr_q[15:0];req_wdata=mem_data;
   req_wstrb=mem_write?4'hf:4'h0;
  end
 end
 always_ff @(posedge clk) begin
  if(rst) begin
   state<=FETCH_REQ;pc<=RESET_PC;instruction<=0;fault<=0;
   addr_q<=0;branch_target_q<=0;branch_taken_q<=0;mem_data<=0;mem_write<=0;load_rd<=0;writeback_rd<=0;writeback_data<=0;
  end else case(state)
   FETCH_REQ: begin
    if(pc[31:16]!=0 || pc[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else if(req_ready) state<=FETCH_RSP;
   end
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
    7'b0010011: if(!imm_valid) begin fault<=1;state<=STOPPED;end
     else begin writeback_rd<=rd;writeback_data<=imm_result;pc<=pc+4;state<=WRITEBACK;end
    7'b0110011: if(!reg_valid) begin fault<=1;state<=STOPPED;end
     else begin writeback_rd<=rd;writeback_data<=reg_result;pc<=pc+4;state<=WRITEBACK;end
    7'b1101111: begin // JAL
     branch_target_q<=pc+imm_j;writeback_rd<=rd;writeback_data<=pc+4;state<=JUMP_CHECK;
    end
    7'b1100111: begin // JALR clears bit zero, then checks word alignment.
     if(instruction[14:12]!=3'b000) begin fault<=1;state<=STOPPED;end
     else begin
      branch_target_q<=(a+imm_i)&32'hfffffffe;writeback_rd<=rd;writeback_data<=pc+4;state<=JUMP_CHECK;
     end
    end
    7'b0000011: begin // LW
     if(instruction[14:12]!=3'b010) begin
      fault<=1;state<=STOPPED;
     end else begin
      addr_q<=load_addr;mem_data<=0;mem_write<=0;load_rd<=rd;state<=MEM_VALIDATE;
     end
    end
    7'b0100011: begin // SW
     if(instruction[14:12]!=3'b010) begin
      fault<=1;state<=STOPPED;
     end else begin
      addr_q<=store_addr;mem_data<=b;mem_write<=1;load_rd<=0;state<=MEM_VALIDATE;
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
    7'b1110011: begin
     if(instruction!=32'h00100073) fault<=1; // Only EBREAK is implemented.
     state<=STOPPED;
    end
    default: begin fault<=1;state<=STOPPED;end
   endcase
   WRITEBACK: state<=FETCH_REQ;
   BRANCH_CHECK: if(branch_taken_q) begin
    if(branch_target_q[31:16]!=0 || branch_target_q[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else begin pc<=branch_target_q;state<=FETCH_REQ;end
   end else begin pc<=pc+4;state<=FETCH_REQ;end
   JUMP_CHECK: if(branch_target_q[31:16]!=0 || branch_target_q[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else begin pc<=branch_target_q;state<=WRITEBACK;end
   MEM_VALIDATE: if(addr_q[31:16]!=0 || addr_q[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else state<=MEM_REQ;
   MEM_REQ: if(req_ready) state<=MEM_RSP;
   MEM_RSP: if(rsp_valid) begin
    if(rsp_error) begin fault<=1;state<=STOPPED;end
    else begin
     pc<=pc+4;
     if(!mem_write) begin writeback_rd<=load_rd;writeback_data<=rsp_rdata;state<=WRITEBACK;end
     else state<=FETCH_REQ;
    end
   end
   STOPPED: state<=STOPPED;
   default: begin fault<=1;state<=STOPPED;end
  endcase
 end
endmodule
