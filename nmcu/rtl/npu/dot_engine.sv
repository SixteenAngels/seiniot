module dot_engine #(parameter LANES=8)(
 input logic clk,rst,start,
 input logic [15:0] length,
 input logic signed [31:0] multiplier,
 input logic [5:0] shift,
 input logic signed [7:0] zero_point,
 input logic relu,
 input logic in_valid,
 output logic in_ready,
 input logic [LANES*8-1:0] x,w,
 output logic out_valid,
 input logic out_ready,
 output logic signed [7:0] result
);
 typedef enum logic [1:0] {IDLE,FEED,OUTPUT} state_t;
 state_t state;
 logic [15:0] remaining;
 logic [LANES-1:0] mask;
 logic signed [31:0] acc,m;
 logic [5:0] sh;
 logic signed [7:0] zp;
 logic activation;
 always_comb begin
   in_ready=state==FEED;
   out_valid=state==OUTPUT;
   for(integer i=0;i<LANES;i=i+1) mask[i]=(i<remaining);
 end
 parallel_mac #(.LANES(LANES)) mac(.clk(clk),.rst(rst),.clear(state==IDLE && start),.enable(in_ready && in_valid),.mask(mask),.x(x),.w(w),.acc(acc));
 requantize quant(.acc(acc),.multiplier(m),.shift(sh),.zero_point(zp),.relu(activation),.result(result));
 always_ff @(posedge clk) begin
   if(rst) begin state<=IDLE; remaining<=0; m<=0; sh<=0; zp<=0; activation<=0; end
   else case(state)
     IDLE: if(start) begin remaining<=length; m<=multiplier; sh<=shift; zp<=zero_point; activation<=relu; state<=length==0?OUTPUT:FEED; end
     FEED: if(in_valid) begin
       if(remaining<=LANES) begin remaining<=0; state<=OUTPUT; end
       else remaining<=remaining-LANES;
     end
     OUTPUT: if(out_ready) state<=IDLE;
     default: state<=IDLE;
   endcase
 end
endmodule
