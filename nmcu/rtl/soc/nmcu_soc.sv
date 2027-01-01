// Experimental single-master synchronous register fabric for the NMCU.
// NPU: 0x0000..0xEFFF; interval timer: 0xF000..0xF00F.
// The NPU scratchpad must fit below 0xF000 (BANKS*DEPTH <= 14336).
module nmcu_soc #(
 parameter BANKS=4, DEPTH=256, AW=$clog2(BANKS*DEPTH), LANES=4
)(
 input logic clk,rst,
 input logic req_valid,req_write,
 input logic [15:0] req_addr,
 input logic [31:0] req_wdata,
 input logic [3:0] req_wstrb,
 output logic req_ready,
 output logic rsp_valid,rsp_error,
 output logic [31:0] rsp_rdata,
 input logic rsp_ready,
 output logic timer_irq,npu_irq
);
 typedef enum logic [2:0] {IDLE,TIMER_ACCESS,NPU_REQUEST,NPU_RESPONSE,RESPONSE} state_t;
 state_t state;
 logic saved_write;
 logic [15:0] saved_addr;
 logic [31:0] saved_wdata;
 logic [3:0] saved_wstrb;
 logic timer_req,timer_ready,timer_error;
 logic [31:0] timer_rdata;
 logic npu_req_valid,npu_req_ready,npu_rsp_valid,npu_rsp_ready,npu_rsp_error;
 logic [31:0] npu_rsp_rdata;

 assign req_ready=!rst && state==IDLE;
 assign rsp_valid=!rst && state==RESPONSE;
 assign timer_req=state==TIMER_ACCESS;
 assign npu_req_valid=state==NPU_REQUEST;
 assign npu_rsp_ready=state==NPU_RESPONSE;

 interval_timer timer(
  .clk(clk),.rst(rst),.req(timer_req),.write(saved_write),.addr(saved_addr[3:0]),
  .wdata(saved_wdata),.wstrb(saved_wstrb),.ready(timer_ready),.error(timer_error),
  .rdata(timer_rdata),.irq(timer_irq)
 );
 nmcu_mmio #(.BANKS(BANKS),.DEPTH(DEPTH),.AW(AW),.LANES(LANES)) npu(
  .clk(clk),.rst(rst),.req_valid(npu_req_valid),.req_write(saved_write),
  .req_addr(saved_addr),.req_wdata(saved_wdata),.req_ready(npu_req_ready),
  .rsp_valid(npu_rsp_valid),.rsp_error(npu_rsp_error),.rsp_rdata(npu_rsp_rdata),
  .rsp_ready(npu_rsp_ready),.irq(npu_irq)
 );

 always_ff @(posedge clk) begin
  if(rst) begin
   state<=IDLE;saved_write<=0;saved_addr<=0;saved_wdata<=0;saved_wstrb<=0;
   rsp_error<=0;rsp_rdata<=0;
  end else begin
   case(state)
    IDLE: if(req_valid && req_ready) begin
     saved_write<=req_write;saved_addr<=req_addr;
     saved_wdata<=req_wdata;saved_wstrb<=req_wstrb;
     if(req_addr[15:4]==12'hf00) state<=TIMER_ACCESS;
     else if(req_addr<16'hf000 && (!req_write || req_wstrb==4'hf))
      state<=NPU_REQUEST;
     else begin rsp_error<=1;rsp_rdata<=0;state<=RESPONSE;end
    end
    TIMER_ACCESS: if(timer_ready) begin
     rsp_error<=timer_error;rsp_rdata<=timer_rdata;state<=RESPONSE;
    end
    NPU_REQUEST: if(npu_req_ready) state<=NPU_RESPONSE;
    NPU_RESPONSE: if(npu_rsp_valid) begin
     rsp_error<=npu_rsp_error;rsp_rdata<=npu_rsp_rdata;state<=RESPONSE;
    end
    RESPONSE: if(rsp_ready) state<=IDLE;
    default: state<=IDLE;
   endcase
  end
 end
endmodule
