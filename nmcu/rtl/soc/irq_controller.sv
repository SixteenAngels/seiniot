// Two-source synchronous interrupt latch and mask. Event wins over clear.
module irq_controller(
 input logic clk,rst,
 input logic [1:0] sources,
 input logic req,write,
 input logic [3:0] addr,
 input logic [31:0] wdata,
 input logic [3:0] wstrb,
 output logic ready,error,
 output logic [31:0] rdata,
 output logic irq
);
 logic [1:0] pending,enabled,clear_mask;
 logic valid_access;
 assign ready=req && !rst;
 assign error=req && !rst && (!valid_access || addr[1:0]!=0);
 assign irq=|(pending & enabled);
 always_comb begin
  valid_access=1;rdata=0;clear_mask=0;
  case(addr)
   4'h0: begin rdata={30'b0,pending};if(write)valid_access=0;end
   4'h4: rdata={30'b0,enabled};
   4'h8: if(!write) valid_access=0;
   4'hc: begin rdata={30'b0,(pending & enabled)};if(write)valid_access=0;end
   default: valid_access=0;
  endcase
  if(req && write && addr==4'h8 && wstrb[0] && !rst) clear_mask=wdata[1:0];
 end
 always_ff @(posedge clk) begin
  if(rst) begin pending<=0;enabled<=0;end
  else begin
   pending<=(pending & ~clear_mask)|sources;
   if(req && write && addr==4'h4 && wstrb[0] && !error) enabled<=wdata[1:0];
  end
 end
endmodule
