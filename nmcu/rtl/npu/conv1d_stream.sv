module conv1d_stream #(parameter AW=16, LANES=8)(
 input logic clk,rst,start,
 input logic [AW-1:0] samples,taps,
 output logic busy,done,error,
 output logic valid,
 input logic ready,
 output logic [AW-1:0] sample_base,weight_base,output_index,
 output logic [LANES-1:0] mask,
 output logic first_group,last_group
);
 logic [AW-1:0] n,k,pos,offset;
 always_comb begin
 valid=busy;
 sample_base=pos+offset;
 weight_base=offset;
 output_index=pos;
 first_group=offset==0;
 last_group=({1'b0,offset}+LANES >= {1'b0,k});
 for(integer i=0;i<LANES;i=i+1) mask[i]=busy && ({1'b0,offset}+i < {1'b0,k});
 end
 always_ff @(posedge clk) begin
 if(rst) begin busy<=0;done<=0;error<=0;n<=0;k<=0;pos<=0;offset<=0;end
 else begin
 done<=0;
 if(!busy && start) begin
 error<=0;pos<=0;offset<=0;n<=samples;k<=taps;
 if(taps==0 || taps>samples) begin error<=1;done<=1;end
 else busy<=1;
 end else if(busy && ready) begin
 if(last_group) begin
 offset<=0;
 if(pos==n-k) begin busy<=0;done<=1;end
 else pos<=pos+1'b1;
 end else offset<=offset+LANES;
 end
 end
 end
endmodule
