// Experimental single-channel valid 1D cross-correlation; one INT8 per word.
module banked_conv1d #(parameter BANKS=4, DEPTH=256, AW=$clog2(BANKS*DEPTH), LANES=8)(
 input logic clk,rst,
 input logic host_req,host_we,input logic [AW-1:0] host_addr,input logic [31:0] host_wdata,
 output logic host_ready,host_valid,output logic [31:0] host_rdata,
 input logic dma_start,input logic [AW-1:0] dma_src,dma_dst,input logic [AW:0] dma_count,
 output logic dma_busy,dma_done,dma_error,
 input logic start,input logic [AW-1:0] input_base,weight_base,output_base,
 input logic [AW:0] samples,taps,input logic signed [31:0] multiplier,input logic [5:0] shift,input logic signed [7:0] zero_point,input logic relu,
 output logic busy,done,error
);
 typedef enum logic [2:0] {IDLE,CALC_RANGES,CALC_OUTPUT,VALIDATE,ISSUE,WAIT_NPU,WRITE_RESULT} state_t;
 state_t state;
 logic [AW-1:0] ib,wb,ob;logic [AW:0] n,k,index;
 logic signed [31:0] mult;logic [5:0] sh;logic signed [7:0] zp;logic activation;
 logic [AW+1:0] in_end,weight_end,out_end,out_count;
 logic basic_invalid,invalid,npu_busy,npu_done,npu_error;logic signed [7:0] npu_result,held_result;
 logic sub_req,sub_we,sub_ready,sub_valid;logic [AW-1:0] sub_addr;logic [31:0] sub_wdata,sub_rdata;
 // Keep request generation separate from ready/valid response logic.
 assign busy=(state!=IDLE);
 assign invalid=(basic_invalid || in_end>BANKS*DEPTH || weight_end>BANKS*DEPTH || out_end>BANKS*DEPTH ||
   ({2'b0,ob}<in_end && {2'b0,ib}<out_end) || ({2'b0,ob}<weight_end && {2'b0,wb}<out_end));
 assign sub_req=(state==WRITE_RESULT) || (!busy && !start && host_req);
 assign sub_we=(state==WRITE_RESULT) || host_we;
 assign sub_addr=(state==WRITE_RESULT)?ob+index:host_addr;
 assign sub_wdata=(state==WRITE_RESULT)?{{24{held_result[7]}},held_result}:host_wdata;
 assign host_ready=!busy && !start && sub_ready;
 assign host_valid=!busy && !start && sub_valid;
 assign host_rdata=sub_rdata;
 banked_dot_subsystem #(.BANKS(BANKS),.DEPTH(DEPTH),.AW(AW),.LANES(LANES)) engine(
  .clk(clk),.rst(rst),.host_req(sub_req),.host_we(sub_we),.host_addr(sub_addr),.host_wdata(sub_wdata),.host_ready(sub_ready),.host_valid(sub_valid),.host_rdata(sub_rdata),
  .dma_start(dma_start && !busy && !start),.dma_src(dma_src),.dma_dst(dma_dst),.dma_count(dma_count),.dma_busy(dma_busy),.dma_done(dma_done),.dma_error(dma_error),
  .npu_start(state==ISSUE),.x_base(ib+index),.w_base(wb),.length(k),.multiplier(mult),.shift(sh),.zero_point(zp),.relu(activation),
  .npu_busy(npu_busy),.npu_done(npu_done),.npu_error(npu_error),.npu_result(npu_result));
 always_ff @(posedge clk) begin
  if(rst) begin state<=IDLE;done<=0;error<=0;ib<=0;wb<=0;ob<=0;n<=0;k<=0;index<=0;mult<=0;sh<=0;zp<=0;activation<=0;held_result<=0;in_end<=0;weight_end<=0;out_end<=0;out_count<=0;basic_invalid<=0;end
  else begin
   done<=0;
   case(state)
    IDLE: if(start && !dma_busy && !dma_start) begin
     error<=0;ib<=input_base;wb<=weight_base;ob<=output_base;n<=samples;k<=taps;index<=0;
     mult<=multiplier;sh<=shift;zp<=zero_point;activation<=relu;state<=CALC_RANGES;
    end
    CALC_RANGES: begin
     basic_invalid<=(n==0 || k==0 || k>n);
     in_end<={2'b0,ib}+{1'b0,n};weight_end<={2'b0,wb}+{1'b0,k};
     out_count<={1'b0,n}-{1'b0,k}+1'b1;state<=CALC_OUTPUT;
    end
    CALC_OUTPUT: begin out_end<={2'b0,ob}+out_count;state<=VALIDATE;end
    VALIDATE: if(invalid) begin error<=1;done<=1;state<=IDLE;end else state<=ISSUE;
    ISSUE: state<=WAIT_NPU;
    WAIT_NPU: if(npu_done) begin
     if(npu_error) begin error<=1;done<=1;state<=IDLE;end
     else begin held_result<=npu_result;state<=WRITE_RESULT;end
    end
    WRITE_RESULT: if(sub_ready) begin
     if(index==n-k) begin done<=1;state<=IDLE;end
     else begin index<=index+1'b1;state<=ISSUE;end
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule

