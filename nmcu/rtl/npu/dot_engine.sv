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
 typedef enum logic [2:0] {IDLE,FEED,DRAIN,QUANT_MULT,QUANT_SHIFT,QUANT_OFFSET,OUTPUT} state_t;
 state_t state;
 logic [15:0] remaining;
 logic [LANES-1:0] mask;
 logic signed [31:0] acc,m;
 logic [5:0] sh;
 logic signed [7:0] zp;
 logic activation;
 logic signed [63:0] product,shifted,scaled;
 always_comb begin
   in_ready=state==FEED;
   out_valid=state==OUTPUT;
   for(integer i=0;i<LANES;i=i+1) mask[i]=(i<remaining);
   if(activation && scaled < $signed(zp)) result=zp;
   else if(scaled>64'sd127) result=8'sd127;
   else if(scaled < -64'sd128) result=-8'sd128;
   else result=scaled[7:0];
 end
 parallel_mac_pipe #(.LANES(LANES)) mac(.clk(clk),.rst(rst),.clear(state==IDLE && start),.enable(in_ready && in_valid),.mask(mask),.x(x),.w(w),.acc(acc));
 always_ff @(posedge clk) begin
   if(rst) begin state<=IDLE;remaining<=0;m<=0;sh<=0;zp<=0;activation<=0;product<=0;shifted<=0;scaled<=0;end
   else case(state)
     IDLE: if(start) begin remaining<=length;m<=multiplier;sh<=shift;zp<=zero_point;activation<=relu;state<=length==0?QUANT_MULT:FEED;end
     FEED: if(in_valid) begin
       if(remaining<=LANES) begin remaining<=0;state<=DRAIN;end
       else remaining<=remaining-LANES;
     end
     DRAIN: state<=QUANT_MULT;
     QUANT_MULT: begin product<=$signed(acc)*$signed(m);state<=QUANT_SHIFT;end
     QUANT_SHIFT: begin shifted<=$signed(product) >>> sh;state<=QUANT_OFFSET;end
     QUANT_OFFSET: begin scaled<=$signed(shifted)+$signed({{56{zp[7]}},zp});state<=OUTPUT;end
     OUTPUT: if(out_ready) state<=IDLE;
     default: state<=IDLE;
   endcase
 end
endmodule
