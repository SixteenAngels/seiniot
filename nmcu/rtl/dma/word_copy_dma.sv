module word_copy_dma #(parameter AW=10, WIDTH=32)(
 input logic clk,rst,start,
 input logic [AW-1:0] src,dst,
 input logic [AW:0] count,
 output logic busy,done,error,
 output logic req,we,
 output logic [AW-1:0] addr,
 output logic [WIDTH-1:0] wdata,
 input logic ready,valid,
 input logic [WIDTH-1:0] rdata
);
 typedef enum logic [1:0] {IDLE,READ_REQ,READ_WAIT,WRITE_REQ} state_t;
 state_t state;
 logic [AW-1:0] s,d;
 logic [AW:0] left;
 logic [WIDTH-1:0] buffer_word;
 logic [AW+1:0] src_end,dst_end;
 always_comb begin
   src_end={2'b0,src}+{1'b0,count};
   dst_end={2'b0,dst}+{1'b0,count};
   busy=(state!=IDLE);
   req=!rst && (state==READ_REQ || state==WRITE_REQ);
   we=(state==WRITE_REQ);
   addr=we?d:s;
   wdata=buffer_word;
 end
 always_ff @(posedge clk) begin
   if(rst) begin
     state<=IDLE; done<=0; error<=0; s<=0; d<=0; left<=0; buffer_word<=0;
   end else begin
     done<=0;
     case(state)
       IDLE: if(start) begin
         error<=0;
         if(count==0) done<=1;
         else if(src_end>( ({{(AW+1){1'b0}},1'b1}) << AW) ||
                 dst_end>( ({{(AW+1){1'b0}},1'b1}) << AW) ||
                 (dst>src && {2'b0,dst}<src_end)) begin
           error<=1; done<=1;
         end else begin s<=src; d<=dst; left<=count; state<=READ_REQ; end
       end
       READ_REQ: if(ready) state<=READ_WAIT;
       READ_WAIT: if(valid) begin buffer_word<=rdata; state<=WRITE_REQ; end
       WRITE_REQ: if(ready) begin
         if(left==1) begin state<=IDLE; done<=1; end
         else begin s<=s+1'b1; d<=d+1'b1; left<=left-1'b1; state<=READ_REQ; end
       end
       default: state<=IDLE;
     endcase
   end
 end
endmodule
