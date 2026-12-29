module parallel_mac #(parameter LANES=8)(input logic clk,rst,clear,enable,input logic [LANES-1:0] mask,input logic [LANES*8-1:0] x,w,output logic signed [31:0] acc);
logic signed [31:0] sum;
logic signed [15:0] products[0:LANES-1];
always_comb begin
 sum=0;
 for(integer i=0;i<LANES;i=i+1) begin
 products[i]=$signed(x[i*8+:8])*$signed(w[i*8+:8]);
 if(mask[i]) sum=sum+{{16{products[i][15]}},products[i]};
 end
end
always_ff @(posedge clk) begin
 if(rst||clear) acc<=0;
 else if(enable) acc<=acc+sum;
end
endmodule
