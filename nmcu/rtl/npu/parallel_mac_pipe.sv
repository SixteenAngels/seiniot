// One-cycle reduction pipeline; accepts one vector each enabled cycle.
module parallel_mac_pipe #(parameter LANES=8)(
 input logic clk,rst,clear,enable,
 input logic [LANES-1:0] mask,input logic [LANES*8-1:0] x,w,
 output logic signed [31:0] acc
);
 localparam integer LEAVES=1 << $clog2(LANES);
 // An INT8 product is 16 bits; the lane sum needs only log2(LANES) extra bits.
 localparam integer SUM_W=16+$clog2(LANES);
 wire signed [SUM_W-1:0] tree[1:2*LEAVES-1] /* verilator split_var */;
 logic signed [SUM_W-1:0] pending_sum;
 logic pending;
 for(genvar i=0;i<LEAVES;i=i+1) begin: leaf
  if(i<LANES) begin: used
   wire signed [15:0] product;
   assign product=$signed(x[i*8+:8])*$signed(w[i*8+:8]);
   assign tree[LEAVES+i]=mask[i]?{{(SUM_W-16){product[15]}},product}:{SUM_W{1'b0}};
  end else begin: unused
   assign tree[LEAVES+i]={SUM_W{1'b0}};
  end
 end
 for(genvar i=1;i<LEAVES;i=i+1) begin: reduction
  assign tree[i]=tree[2*i]+tree[2*i+1];
 end
 always_ff @(posedge clk) begin
  if(rst||clear) begin pending<=0;pending_sum<=0;acc<=0;end
  else begin
   pending<=enable;
   if(enable) pending_sum<=tree[1];
   if(pending) acc<=acc+{{(32-SUM_W){pending_sum[SUM_W-1]}},pending_sum};
  end
 end
endmodule
