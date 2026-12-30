// Balanced reduction avoids a serial chain of LANES additions.
module parallel_mac #(parameter LANES=8)(input logic clk,rst,clear,enable,input logic [LANES-1:0] mask,input logic [LANES*8-1:0] x,w,output logic signed [31:0] acc);
 localparam integer LEAVES=(1 << $clog2(LANES));
 wire signed [31:0] tree [1:2*LEAVES-1];
 for(genvar i=0;i<LEAVES;i=i+1) begin: leaf
  if(i<LANES) begin: used
   wire signed [15:0] product;
   assign product=$signed(x[i*8+:8])*$signed(w[i*8+:8]);
   assign tree[LEAVES+i]=mask[i]?{{16{product[15]}},product}:32'b0;
  end else begin: unused
   assign tree[LEAVES+i]=32'b0;
  end
 end
 for(genvar i=1;i<LEAVES;i=i+1) begin: reduction
  assign tree[i]=tree[2*i]+tree[2*i+1];
 end
 always_ff @(posedge clk) begin
  if(rst||clear) acc<=0;
  else if(enable) acc<=acc+tree[1];
 end
endmodule
