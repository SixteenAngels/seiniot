// 16-byte framed request/response bridge over a synchronous byte stream.
// CRC detects accidental corruption; it does not authenticate messages.
module nmcu_frame_bridge #(parameter integer TIMEOUT=4096)(
 input logic clk,rst,
 input logic rx_valid,input logic [7:0] rx_data,output logic rx_ready,
 output logic tx_valid,output logic [7:0] tx_data,input logic tx_ready,
 output logic req_valid,req_write,output logic [15:0] req_addr,output logic [31:0] req_wdata,input logic req_ready,
 input logic rsp_valid,rsp_error,input logic [31:0] rsp_rdata,output logic rsp_ready
);
 localparam integer TW=(TIMEOUT<=1)?1:$clog2(TIMEOUT+1);
 typedef enum logic [2:0] {SYNC,RX,REQUEST,WAIT_RESPONSE,TX} state_t;
 state_t state;
 logic [3:0] rx_index,tx_index;
 logic [TW-1:0] age;
 logic [7:0] version,op,seq,crc_high,status;
 logic reserved_nonzero;
 logic [15:0] rx_crc,tx_crc,address_reg;
 logic [31:0] data_reg,response_data;
 function automatic [15:0] crc16_byte(input [15:0] crc,input [7:0] data);
  reg [15:0] v;
  begin
   v=crc^{data,8'b0};
   for(integer i=0;i<8;i=i+1) begin
    if(v[15])v=(v<<1)^16'h1021;else v=v<<1;
   end
   crc16_byte=v;
  end
 endfunction
 assign rx_ready=(state==SYNC || state==RX);
 assign tx_valid=(state==TX);
 assign req_valid=(state==REQUEST);
 assign req_write=(op==8'h02);
 assign req_addr=address_reg;
 assign req_wdata=data_reg;
 assign rsp_ready=(state==WAIT_RESPONSE);
 always_comb begin
  case(tx_index)
   0:tx_data=8'h5a;1:tx_data=8'h01;2:tx_data=status;3:tx_data=seq;
   4:tx_data=response_data[31:24];5:tx_data=response_data[23:16];
   6:tx_data=response_data[15:8];7:tx_data=response_data[7:0];
   8,9,10,11,12,13:tx_data=0;
   14:tx_data=tx_crc[15:8];15:tx_data=tx_crc[7:0];
   default:tx_data=0;
  endcase
 end
 always_ff @(posedge clk) begin
  if(rst) begin
   state<=SYNC;rx_index<=0;tx_index<=0;age<=0;version<=0;op<=0;seq<=0;
   crc_high<=0;status<=0;reserved_nonzero<=0;rx_crc<=16'hffff;tx_crc<=16'hffff;
   address_reg<=0;data_reg<=0;response_data<=0;
  end else case(state)
   SYNC: if(rx_valid && rx_data==8'ha5) begin
    rx_crc<=crc16_byte(16'hffff,rx_data);rx_index<=1;age<=0;version<=0;op<=0;
    seq<=0;address_reg<=0;data_reg<=0;reserved_nonzero<=0;state<=RX;
   end
   RX: if(rx_valid) begin
    age<=0;
    case(rx_index)
     1:version<=rx_data;
     2:op<=rx_data;
     3:seq<=rx_data;
     4:address_reg[15:8]<=rx_data;
     5:address_reg[7:0]<=rx_data;
     6:data_reg[31:24]<=rx_data;
     7:data_reg[23:16]<=rx_data;
     8:data_reg[15:8]<=rx_data;
     9:data_reg[7:0]<=rx_data;
     10,11,12,13:if(rx_data!=0)reserved_nonzero<=1;
     14:crc_high<=rx_data;
     15:begin
      if({crc_high,rx_data}!=rx_crc || version!=8'h01 || (op!=8'h01 && op!=8'h02) ||
         reserved_nonzero || (op==8'h01 && data_reg!=0)) begin
       status<=8'h01;response_data<=0;tx_crc<=16'hffff;tx_index<=0;state<=TX;
      end else state<=REQUEST;
     end
     default:state<=SYNC;
    endcase
    if(rx_index<14)rx_crc<=crc16_byte(rx_crc,rx_data);
    if(rx_index<15)rx_index<=rx_index+1'b1;
   end else if(age==TIMEOUT-1) begin state<=SYNC;age<=0;end
   else age<=age+1'b1;
   REQUEST: if(req_ready)state<=WAIT_RESPONSE;
   WAIT_RESPONSE: if(rsp_valid) begin
    status<=rsp_error?8'h02:8'h00;response_data<=rsp_error?32'b0:rsp_rdata;
    tx_crc<=16'hffff;tx_index<=0;state<=TX;
   end
   TX: if(tx_ready) begin
    if(tx_index<14)tx_crc<=crc16_byte(tx_crc,tx_data);
    if(tx_index==15) begin state<=SYNC;tx_index<=0;end
    else tx_index<=tx_index+1'b1;
   end
   default:state<=SYNC;
  endcase
 end
endmodule
