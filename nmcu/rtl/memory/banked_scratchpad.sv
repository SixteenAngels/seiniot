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
 // One operation per bank per cycle; fixed priority by requester index.
 // Requesters must hold requests until ready. Read response follows acceptance.
 logic [WIDTH-1:0] mem [0:BANKS-1][0:DEPTH-1];
 integer owner [0:BANKS-1];
 integer b,p;
 always_comb begin
   ready='0;
   for (integer i=0;i<BANKS;i=i+1) owner[i]=-1;
   if (!rst) begin
     for (integer j=0;j<BANKS;j=j+1) begin
       if(req[j] && addr[j*AW+:AW] < BANKS*DEPTH) begin
         if(owner[addr[j*AW+:AW]%BANKS]==-1) begin
           owner[addr[j*AW+:AW]%BANKS]=j;
           ready[j]=1'b1;
         end
       end
     end
   end
 end
 always_ff @(posedge clk) begin
   valid <= '0;
   if(rst) rdata <= '0;
   else begin
     for(integer k=0;k<BANKS;k=k+1) begin
       if(owner[k]>=0) begin
         if(we[owner[k]])
           mem[k][addr[owner[k]*AW+:AW]/BANKS] <= wdata[owner[k]*WIDTH+:WIDTH];
         else begin
           rdata[owner[k]*WIDTH+:WIDTH] <= mem[k][addr[owner[k]*AW+:AW]/BANKS];
           valid[owner[k]] <= 1'b1;
         end
       end
     end
   end
 end
endmodule
