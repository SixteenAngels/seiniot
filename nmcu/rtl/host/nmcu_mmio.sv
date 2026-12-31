// Synchronous single-request laboratory register interface; not an SPI PHY.
module nmcu_mmio #(parameter BANKS=4,DEPTH=256,AW=$clog2(BANKS*DEPTH),LANES=4)(
 input logic clk,rst,
 input logic req_valid,req_write,input logic [15:0] req_addr,input logic [31:0] req_wdata,
 output logic req_ready,
 output logic rsp_valid,rsp_error,output logic [31:0] rsp_rdata,input logic rsp_ready,
 output logic irq
);
 localparam integer WORDS=BANKS*DEPTH;
 localparam logic [15:0] MEM_BASE=16'h1000;
 typedef enum logic [1:0] {IDLE,MEM_ACCEPT,MEM_RESPONSE,MEM_WRITE_ACK} state_t;
 state_t state;
 logic [AW-1:0] ib,wb,ob,ds,dd;
 logic [AW:0] n,k,dc;
 logic signed [31:0] mult;
 logic [5:0] sh;logic signed [7:0] zp;logic relu;
 logic cstart,dstart,cbusy,cdone,cerror,dbusy,ddone,derror;
 logic csticky,cfailed,dsticky,dfailed;
 logic hreq,hwe,hready,hvalid;logic [AW-1:0] haddr;
 logic [31:0] hwdata,hrdata;
 logic mem_we;logic [AW-1:0] mem_addr;logic [31:0] mem_wdata;
 logic [16:0] mem_offset;
 logic mem_range,engines_busy;
 assign mem_offset={1'b0,req_addr}-{1'b0,MEM_BASE};
 assign mem_range=(req_addr>=MEM_BASE) && (mem_offset<WORDS*4);
 assign engines_busy=cbusy || dbusy || cstart || dstart;
 assign req_ready=!rst && state==IDLE && !rsp_valid;
 assign irq=csticky || dsticky;
 assign hreq=(state==MEM_ACCEPT);
 assign hwe=mem_we;assign haddr=mem_addr;assign hwdata=mem_wdata;
 banked_conv1d #(.BANKS(BANKS),.DEPTH(DEPTH),.AW(AW),.LANES(LANES)) core(
  .clk(clk),.rst(rst),.host_req(hreq),.host_we(hwe),.host_addr(haddr),.host_wdata(hwdata),.host_ready(hready),.host_valid(hvalid),.host_rdata(hrdata),
  .dma_start(dstart),.dma_src(ds),.dma_dst(dd),.dma_count(dc),.dma_busy(dbusy),.dma_done(ddone),.dma_error(derror),
  .start(cstart),.input_base(ib),.weight_base(wb),.output_base(ob),.samples(n),.taps(k),.multiplier(mult),.shift(sh),.zero_point(zp),.relu(relu),.busy(cbusy),.done(cdone),.error(cerror));
 always_ff @(posedge clk) begin
  if(rst) begin
   state<=IDLE;rsp_valid<=0;rsp_error<=0;rsp_rdata<=0;
   ib<=0;wb<=0;ob<=0;ds<=0;dd<=0;n<=0;k<=0;dc<=0;mult<=0;sh<=0;zp<=0;relu<=0;
   cstart<=0;dstart<=0;csticky<=0;cfailed<=0;dsticky<=0;dfailed<=0;
   mem_we<=0;mem_addr<=0;mem_wdata<=0;
  end else begin
   cstart<=0;dstart<=0;
   if(rsp_valid && rsp_ready) rsp_valid<=0;
   case(state)
    IDLE: if(req_valid && req_ready) begin
     rsp_error<=0;rsp_rdata<=0;
     if(req_addr[1:0]!=0) begin rsp_valid<=1;rsp_error<=1;end
     else if(mem_range) begin
      if(engines_busy) begin rsp_valid<=1;rsp_error<=1;end
      else begin mem_we<=req_write;mem_addr<=mem_offset[AW+1:2];mem_wdata<=req_wdata;state<=MEM_ACCEPT;end
     end else if(req_addr==16'h0000 && !req_write) begin rsp_valid<=1;rsp_rdata<=32'h5345494e;end
     else if(req_addr==16'h0004 && !req_write) begin rsp_valid<=1;rsp_rdata<={26'b0,dfailed,dsticky,cfailed,csticky,dbusy,cbusy};end
     else if(req_addr==16'h0008 && req_write) begin
      rsp_valid<=1;
      if((req_wdata & 32'hfffffff0)!=0 || req_wdata[1:0]==2'b11 ||
         ((req_wdata[0] || req_wdata[1]) && (engines_busy || cdone || ddone))) rsp_error<=1;
      else begin
       if(req_wdata[2]) begin csticky<=0;cfailed<=0;end
       if(req_wdata[3]) begin dsticky<=0;dfailed<=0;end
       if(req_wdata[0]) begin cstart<=1;csticky<=0;cfailed<=0;end
       if(req_wdata[1]) begin dstart<=1;dsticky<=0;dfailed<=0;end
      end
     end else if(req_addr>=16'h0010 && req_addr<=16'h0034) begin
      rsp_valid<=1;
      if(req_write && engines_busy) rsp_error<=1;
      else case(req_addr)
       16'h0010: if(req_write) begin if(req_wdata>=WORDS)rsp_error<=1;else ib<=req_wdata[AW-1:0];end else rsp_rdata<=ib;
       16'h0014: if(req_write) begin if(req_wdata>=WORDS)rsp_error<=1;else wb<=req_wdata[AW-1:0];end else rsp_rdata<=wb;
       16'h0018: if(req_write) begin if(req_wdata>=WORDS)rsp_error<=1;else ob<=req_wdata[AW-1:0];end else rsp_rdata<=ob;
       16'h001c: if(req_write) begin if(req_wdata>WORDS)rsp_error<=1;else n<=req_wdata[AW:0];end else rsp_rdata<=n;
       16'h0020: if(req_write) begin if(req_wdata>WORDS)rsp_error<=1;else k<=req_wdata[AW:0];end else rsp_rdata<=k;
       16'h0024: if(req_write) mult<=req_wdata;else rsp_rdata<=mult;
       16'h0028: if(req_write) begin
        if((req_wdata & 32'hfffe00c0)!=0)rsp_error<=1;
        else begin sh<=req_wdata[5:0];zp<=req_wdata[15:8];relu<=req_wdata[16];end
       end else rsp_rdata<={15'b0,relu,zp,2'b0,sh};
       16'h002c: if(req_write) begin if(req_wdata>=WORDS)rsp_error<=1;else ds<=req_wdata[AW-1:0];end else rsp_rdata<=ds;
       16'h0030: if(req_write) begin if(req_wdata>=WORDS)rsp_error<=1;else dd<=req_wdata[AW-1:0];end else rsp_rdata<=dd;
       16'h0034: if(req_write) begin if(req_wdata>WORDS)rsp_error<=1;else dc<=req_wdata[AW:0];end else rsp_rdata<=dc;
       default: rsp_error<=1;
      endcase
     end else begin rsp_valid<=1;rsp_error<=1;end
    end
    MEM_ACCEPT: if(hready) begin
     if(mem_we) state<=MEM_WRITE_ACK;
     else state<=MEM_RESPONSE;
    end
    // Decouple the memory grant path from the response register enables.
    MEM_WRITE_ACK: begin rsp_valid<=1;rsp_error<=0;rsp_rdata<=0;state<=IDLE;end
    MEM_RESPONSE: if(hvalid) begin rsp_valid<=1;rsp_error<=0;rsp_rdata<=hrdata;state<=IDLE;end
    default: state<=IDLE;
   endcase
   // Completion wins over a simultaneous software clear, avoiding lost events.
   if(cdone) begin csticky<=1;if(cerror)cfailed<=1;end
   if(ddone) begin dsticky<=1;if(derror)dfailed<=1;end
  end
 end
endmodule
