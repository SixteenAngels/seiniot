// One synchronous read OR write per bank each cycle. Lower requester index wins.
// Bank reads return one cycle after acceptance; rdata is meaningful only on valid.
module banked_scratchpad #(
 parameter integer BANKS=4, DEPTH=256, WIDTH=32,
 parameter integer AW=$clog2(BANKS*DEPTH)
)(
 input logic clk, rst,
 input logic [BANKS-1:0] req, we,
 input logic [BANKS*AW-1:0] addr,
 input logic [BANKS*WIDTH-1:0] wdata,
 output logic [BANKS-1:0] ready, valid,
 output logic [BANKS*WIDTH-1:0] rdata
);
 localparam integer ROW_W=(DEPTH<=1)?1:$clog2(DEPTH);
 localparam integer RID_W=(BANKS<=1)?1:$clog2(BANKS);
 logic [BANKS-1:0] grant [0:BANKS-1];
 logic [BANKS-1:0] bank_valid;
 logic [RID_W-1:0] bank_reader [0:BANKS-1];
 logic [WIDTH-1:0] bank_rdata [0:BANKS-1];
 for(genvar b=0;b<BANKS;b=b+1) begin: banks
  logic [WIDTH-1:0] ram [0:DEPTH-1];
  logic selected,write_enable;
  logic [RID_W-1:0] chosen;
  logic [ROW_W-1:0] row;
  logic [WIDTH-1:0] data_in;
  always_comb begin
   selected=0;write_enable=0;chosen=0;row=0;data_in=0;grant[b]='0;
   for(integer p=0;p<BANKS;p=p+1) begin
    if(!selected && req[p] && addr[p*AW+:AW] < BANKS*DEPTH && (addr[p*AW+:AW] % BANKS)==b) begin
     selected=1;chosen=p;row=addr[p*AW+:AW]/BANKS;
     write_enable=we[p];data_in=wdata[p*WIDTH+:WIDTH];grant[b][p]=!rst;
    end
   end
  end
  // Reset only response metadata so the memory can map to FPGA RAM.
  always_ff @(posedge clk) begin
   if(rst) begin bank_valid[b]<=0;bank_reader[b]<=0;end
   else begin
    bank_valid[b]<=selected && !write_enable;
    if(selected && !write_enable) bank_reader[b]<=chosen;
   end
   if(!rst && selected) begin
    if(write_enable) ram[row]<=data_in;
    else bank_rdata[b]<=ram[row];
   end
  end
 end
 always_comb begin
  ready='0;valid='0;rdata='0;
  for(integer b=0;b<BANKS;b=b+1) begin
   ready=ready|grant[b];
   if(bank_valid[b]) begin
    valid[bank_reader[b]]=1;
    rdata[bank_reader[b]*WIDTH+:WIDTH]=bank_rdata[b];
   end
  end
 end
endmodule
