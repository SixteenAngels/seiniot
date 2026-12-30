module requantize(input logic signed [31:0] acc,multiplier,input logic [5:0] shift,input logic signed [7:0] zero_point,input logic relu,output logic signed [7:0] result);
logic signed [63:0] product,scaled;
always_comb begin
 product=acc*multiplier;
 scaled=($signed(product) >>> shift)+$signed({{56{zero_point[7]}},zero_point});
 if(relu && scaled < $signed(zero_point)) scaled={{56{zero_point[7]}},zero_point};
 if(scaled>127) result=8'sd127;
 else if(scaled < -128) result=-8'sd128;
 else result=scaled[7:0];
end
endmodule
