// Experimental single-master synchronous register fabric for the NMCU.
// NPU: 0x0000..0xBFFF; system RAM: 0xC000..0xDFFF;
// boot ROM: 0xE000..0xEFFF; timer: 0xF000..0xF00F;
// interrupt controller: 0xF010..0xF01F.
// The NPU scratchpad must fit below 0xC000 (BANKS*DEPTH <= 11264).
module nmcu_soc #(
 parameter BANKS=4, DEPTH=256, AW=$clog2(BANKS*DEPTH), LANES=4,
 parameter SYS_RAM_WORDS=64, BOOT_ROM_WORDS=64, BOOT_ROM_FILE=""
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
 output logic timer_irq,npu_irq,soc_irq
);
 typedef enum logic [3:0] {IDLE,DECODE,TIMER_ACCESS,IRQ_ACCESS,RAM_ACCESS,ROM_ACCESS,NPU_REQUEST,NPU_RESPONSE,RESPONSE} state_t;
 state_t state;
 logic saved_write;
 logic [15:0] saved_addr;
 logic [31:0] saved_wdata;
 logic [3:0] saved_wstrb;
 logic timer_req,timer_ready,timer_error;
 logic [31:0] timer_rdata;
 logic irq_req,irq_ready,irq_error;
 logic [31:0] irq_rdata;
 logic npu_req_valid,npu_req_ready,npu_rsp_valid,npu_rsp_ready,npu_rsp_error;
 logic [31:0] npu_rsp_rdata;
 logic [31:0] system_ram [0:SYS_RAM_WORDS-1];
 logic [31:0] boot_rom [0:BOOT_ROM_WORDS-1];
 wire [10:0] ram_index=saved_addr[12:2];
 wire [9:0] rom_index=saved_addr[11:2];

 // The default image is all zero. A hex file may initialize a test image.
 // RAM contents are intentionally not reset.
 initial begin
  for(integer k=0;k<BOOT_ROM_WORDS;k=k+1) boot_rom[k]=0;
  if(BOOT_ROM_FILE!="") $readmemh(BOOT_ROM_FILE,boot_rom);
 end

 assign req_ready=!rst && state==IDLE;
 assign rsp_valid=!rst && state==RESPONSE;
 assign timer_req=state==TIMER_ACCESS;
 assign irq_req=state==IRQ_ACCESS;
 assign npu_req_valid=state==NPU_REQUEST;
 assign npu_rsp_ready=state==NPU_RESPONSE;

 interval_timer timer(
  .clk(clk),.rst(rst),.req(timer_req),.write(saved_write),.addr(saved_addr[3:0]),
  .wdata(saved_wdata),.wstrb(saved_wstrb),.ready(timer_ready),.error(timer_error),
  .rdata(timer_rdata),.irq(timer_irq)
 );
 irq_controller interrupt_controller(
  .clk(clk),.rst(rst),.sources({npu_irq,timer_irq}),.req(irq_req),.write(saved_write),
  .addr(saved_addr[3:0]),.wdata(saved_wdata),.wstrb(saved_wstrb),.ready(irq_ready),
  .error(irq_error),.rdata(irq_rdata),.irq(soc_irq)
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
     state<=DECODE;
    end
    // Decode registered request fields to shorten the CPU-to-fabric path.
    DECODE: begin
     if(saved_addr[15:4]==12'hf00) state<=TIMER_ACCESS;
     else if(saved_addr[15:4]==12'hf01) state<=IRQ_ACCESS;
     else if(saved_addr[15:13]==3'b110) state<=RAM_ACCESS;
     else if(saved_addr[15:12]==4'he) state<=ROM_ACCESS;
     else if(saved_addr<16'hc000 && (!saved_write || saved_wstrb==4'hf))
      state<=NPU_REQUEST;
     else begin rsp_error<=1;rsp_rdata<=0;state<=RESPONSE;end
    end
    TIMER_ACCESS: if(timer_ready) begin
     rsp_error<=timer_error;rsp_rdata<=timer_rdata;state<=RESPONSE;
    end
    IRQ_ACCESS: if(irq_ready) begin
     rsp_error<=irq_error;rsp_rdata<=irq_rdata;state<=RESPONSE;
    end
    RAM_ACCESS: begin
     rsp_rdata<=0;
     if(saved_addr[1:0]!=0 || ram_index>=SYS_RAM_WORDS) rsp_error<=1;
     else begin
      rsp_error<=0;
      if(saved_write) begin
       for(integer k=0;k<4;k=k+1)
        if(saved_wstrb[k]) system_ram[ram_index][8*k+:8]<=saved_wdata[8*k+:8];
      end else rsp_rdata<=system_ram[ram_index];
     end
     state<=RESPONSE;
    end
    ROM_ACCESS: begin
     if(saved_write || saved_addr[1:0]!=0 || rom_index>=BOOT_ROM_WORDS) begin
      rsp_error<=1;rsp_rdata<=0;
     end else begin rsp_error<=0;rsp_rdata<=boot_rom[rom_index];end
     state<=RESPONSE;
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
