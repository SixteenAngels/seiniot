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
 typedef enum logic [2:0] {FETCH_REQ,FETCH_RSP,EXECUTE,MEM_REQ,MEM_RSP,STOPPED} state_t;
 state_t state;
 logic [31:0] pc,instruction,regs [0:31];
 logic [15:0] mem_addr;
 logic [31:0] mem_data;
 logic mem_write;
 logic [4:0] load_rd;
 wire [4:0] rd=instruction[11:7],rs1=instruction[19:15],rs2=instruction[24:20];
 wire [31:0] a=(rs1==0)?32'b0:regs[rs1];
 wire [31:0] b=(rs2==0)?32'b0:regs[rs2];
 wire [31:0] imm_i={{20{instruction[31]}},instruction[31:20]};
 wire [31:0] imm_s={{20{instruction[31]}},instruction[31:25],instruction[11:7]};
 wire [31:0] imm_b={{19{instruction[31]}},instruction[31],instruction[7],instruction[30:25],instruction[11:8],1'b0};
 wire [31:0] load_addr=a+imm_i,store_addr=a+imm_s,branch_target=pc+imm_b;
 assign pc_debug=pc;
 assign halted=(state==STOPPED);
 assign rsp_ready=(state==FETCH_RSP || state==MEM_RSP);
 always_comb begin
  req_valid=0;req_write=0;req_addr=0;req_wdata=0;req_wstrb=0;
  if(state==FETCH_REQ && pc[31:16]==0 && pc[1:0]==0) begin
   req_valid=1;req_addr=pc[15:0];
  end else if(state==MEM_REQ) begin
   req_valid=1;req_write=mem_write;req_addr=mem_addr;req_wdata=mem_data;
   req_wstrb=mem_write?4'hf:4'h0;
  end
 end
 always_ff @(posedge clk) begin
  if(rst) begin
   state<=FETCH_REQ;pc<=RESET_PC;instruction<=0;fault<=0;
   mem_addr<=0;mem_data<=0;mem_write<=0;load_rd<=0;
   for(integer k=0;k<32;k=k+1) regs[k]<=0;
  end else case(state)
   FETCH_REQ: begin
    if(pc[31:16]!=0 || pc[1:0]!=0) begin fault<=1;state<=STOPPED;end
    else if(req_ready) state<=FETCH_RSP;
   end
   FETCH_RSP: if(rsp_valid) begin
    if(rsp_error) begin fault<=1;state<=STOPPED;end
    else begin instruction<=rsp_rdata;state<=EXECUTE;end
   end
   EXECUTE: case(instruction[6:0])
    7'b0110111: begin // LUI
     if(rd!=0) regs[rd]<={instruction[31:12],12'b0};
     pc<=pc+4;state<=FETCH_REQ;
    end
    7'b0010011: case(instruction[14:12])
     3'b000: begin if(rd!=0) regs[rd]<=a+imm_i;pc<=pc+4;state<=FETCH_REQ;end // ADDI
     3'b111: begin if(rd!=0) regs[rd]<=a&imm_i;pc<=pc+4;state<=FETCH_REQ;end // ANDI
     default: begin fault<=1;state<=STOPPED;end
    endcase
    7'b0110011: begin // ADD and SUB only
     if(instruction[14:12]!=3'b000 ||
       (instruction[31:25]!=7'b0000000 && instruction[31:25]!=7'b0100000)) begin
      fault<=1;state<=STOPPED;
     end else begin
      if(rd!=0) regs[rd]<=(instruction[30]?a-b:a+b);
      pc<=pc+4;state<=FETCH_REQ;
     end
    end
    7'b0000011: begin // LW
     if(instruction[14:12]!=3'b010 || load_addr[31:16]!=0 || load_addr[1:0]!=0) begin
      fault<=1;state<=STOPPED;
     end else begin
      mem_addr<=load_addr[15:0];mem_data<=0;mem_write<=0;load_rd<=rd;state<=MEM_REQ;
     end
    end
    7'b0100011: begin // SW
     if(instruction[14:12]!=3'b010 || store_addr[31:16]!=0 || store_addr[1:0]!=0) begin
      fault<=1;state<=STOPPED;
     end else begin
      mem_addr<=store_addr[15:0];mem_data<=b;mem_write<=1;load_rd<=0;state<=MEM_REQ;
     end
    end
    7'b1100011: begin // BEQ and BNE
     if(instruction[14:12]!=3'b000 && instruction[14:12]!=3'b001) begin
      fault<=1;state<=STOPPED;
     end else if((instruction[12] ? a!=b : a==b)) begin
      if(branch_target[31:16]!=0 || branch_target[1:0]!=0) begin fault<=1;state<=STOPPED;end
      else begin pc<=branch_target;state<=FETCH_REQ;end
     end else begin pc<=pc+4;state<=FETCH_REQ;end
    end
    7'b1110011: begin
     if(instruction!=32'h00100073) fault<=1; // Only EBREAK is implemented.
     state<=STOPPED;
    end
    default: begin fault<=1;state<=STOPPED;end
   endcase
   MEM_REQ: if(req_ready) state<=MEM_RSP;
   MEM_RSP: if(rsp_valid) begin
    if(rsp_error) begin fault<=1;state<=STOPPED;end
    else begin
     if(!mem_write && load_rd!=0) regs[load_rd]<=rsp_rdata;
     pc<=pc+4;state<=FETCH_REQ;
    end
   end
   STOPPED: state<=STOPPED;
   default: begin fault<=1;state<=STOPPED;end
  endcase
 end
endmodule
