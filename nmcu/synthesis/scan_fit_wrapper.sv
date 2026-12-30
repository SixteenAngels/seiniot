// Fit-study harness only. Serial scan holds all accelerator inputs observable
// without claiming to implement a production host protocol or board pinout.
module scan_fit_wrapper #(parameter AW=10, DEPTH=256, LANES=4)(
 input wire clk,rst,scan_in,shift_in,commit_inputs,capture_outputs,shift_out,
 output wire scan_out
);
 localparam IN_BITS=9*AW+86;
 localparam OUT_BITS=40;
 reg [IN_BITS-1:0] shadow,controls;
 reg [OUT_BITS-1:0] outputs;
 wire host_req,host_we,dma_start,start,relu;
 wire [AW-1:0] host_addr,dma_src,dma_dst,input_base,weight_base,output_base;
 wire [AW:0] dma_count,samples,taps;
 wire [31:0] host_wdata;
 wire signed [31:0] multiplier;
 wire [5:0] shift;
 wire signed [7:0] zero_point;
 wire host_ready,host_valid,dma_busy,dma_done,dma_error,busy,done,error;
 wire [31:0] host_rdata;
 assign {host_req,host_we,host_addr,host_wdata,dma_start,dma_src,dma_dst,dma_count,
         start,input_base,weight_base,output_base,samples,taps,multiplier,shift,zero_point,relu}=controls;
 assign scan_out=outputs[OUT_BITS-1];
 always @(posedge clk) begin
  if(rst) begin shadow<=0;controls<=0;outputs<=0;end
  else begin
   if(shift_in) shadow<={shadow[IN_BITS-2:0],scan_in};
   if(commit_inputs) controls<=shadow;
   if(capture_outputs) outputs<={host_ready,host_valid,host_rdata,dma_busy,dma_done,dma_error,busy,done,error};
   else if(shift_out) outputs<={outputs[OUT_BITS-2:0],1'b0};
  end
 end
 banked_conv1d #(.BANKS(4),.DEPTH(DEPTH),.AW(AW),.LANES(LANES)) core(
  .clk(clk),.rst(rst),.host_req(host_req),.host_we(host_we),.host_addr(host_addr),.host_wdata(host_wdata),
  .host_ready(host_ready),.host_valid(host_valid),.host_rdata(host_rdata),
  .dma_start(dma_start),.dma_src(dma_src),.dma_dst(dma_dst),.dma_count(dma_count),.dma_busy(dma_busy),.dma_done(dma_done),.dma_error(dma_error),
  .start(start),.input_base(input_base),.weight_base(weight_base),.output_base(output_base),.samples(samples),.taps(taps),
  .multiplier(multiplier),.shift(shift),.zero_point(zero_point),.relu(relu),.busy(busy),.done(done),.error(error)
 );
endmodule
