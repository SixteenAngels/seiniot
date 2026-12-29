module tb_banked_scratchpad;
 localparam B=4,D=16,W=32,A=6;
 logic clk=0,rst=1;
 always #5 clk=~clk;
 logic [B-1:0] req=0,we=0,ready,valid;
 logic [B*A-1:0] addr=0;
 logic [B*W-1:0] wdata=0,rdata;
 banked_scratchpad #(.BANKS(B),.DEPTH(D),.WIDTH(W)) dut(.*);
 initial begin
   repeat(2) @(negedge clk);
   rst=0; req=4'b1111; we=4'b1111;
   for(integer i=0;i<B;i=i+1) begin
     addr[i*A+:A]=i; wdata[i*W+:W]=100+i;
   end
   #1; if(ready!==4'b1111) $fatal(1,"parallel writes");
   @(negedge clk); we=0;
   @(negedge clk);
   if(valid!==4'b1111) $fatal(1,"read valid");
   for(integer i=0;i<B;i=i+1)
     if(rdata[i*W+:W]!==100+i) $fatal(1,"readback");
   addr=0;
   #1; if(ready!==4'b0001) $fatal(1,"contention priority");
   @(negedge clk);
   if(valid!==4'b0001 || rdata[0+:W]!==100) $fatal(1,"contended read");
   req=4'b1110;
   #1; if(ready!==4'b0010) $fatal(1,"next requester");
   @(negedge clk);
   if(valid!==4'b0010 || rdata[W+:W]!==100) $fatal(1,"retry read");
   req=0; rst=1;
   @(negedge clk);
   if(valid!==0 || ready!==0) $fatal(1,"reset");
   $display("PASS banked scratchpad"); $finish;
 end
 initial begin #1000; $fatal(1,"timeout"); end
endmodule
