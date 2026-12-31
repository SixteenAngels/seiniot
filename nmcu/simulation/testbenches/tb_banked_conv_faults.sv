module tb_banked_conv_faults;
 localparam AW=6;
 logic clk=0,rst=1,host_req=0,host_we=0,dma_start=0,start=0,relu=0;
 always #5 clk=~clk;
 logic [AW-1:0] host_addr=0,dma_src=0,dma_dst=0,input_base=0,weight_base=16,output_base=32;
 logic [AW:0] dma_count=0,samples=4,taps=2;
 logic [31:0] host_wdata=0,host_rdata;logic signed [31:0] multiplier=1;
 logic [5:0] shift=0;logic signed [7:0] zero_point=0;
 logic host_ready,host_valid,dma_busy,dma_done,dma_error,busy,done,error;
 banked_conv1d #(.BANKS(4),.DEPTH(16)) dut(.*);
 task automatic wr(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=1;host_addr=a;host_wdata=v;
 do @(negedge clk); while(!host_ready);host_req=0;host_we=0;
 endtask
 task automatic rd(input integer a,input integer v);
 @(negedge clk);host_req=1;host_we=0;host_addr=a;
 do @(negedge clk); while(!host_ready);host_req=0;
 if(!host_valid || $signed(host_rdata)!==v)$fatal(1,"bad read addr=%0d got=%0d want=%0d",a,$signed(host_rdata),v);
 endtask
 task automatic rejected(input integer ib,input integer wb,input integer ob,input integer n,input integer k);
 @(negedge clk);input_base=ib;weight_base=wb;output_base=ob;samples=n;taps=k;start=1;
 @(negedge clk);start=0;
 while(!done)@(negedge clk);
 if(!error || busy)$fatal(1,"invalid descriptor accepted");
 endtask
 task automatic copy_error(input integer s,input integer d,input integer c);
 @(negedge clk);dma_src=s;dma_dst=d;dma_count=c;dma_start=1;
 @(negedge clk);dma_start=0;while(!dma_done)@(negedge clk);
 if(!dma_error)$fatal(1,"invalid DMA accepted");
 endtask
 initial begin
 repeat(2) @(negedge clk);rst=0;
 wr(0,1);wr(1,2);wr(2,3);wr(3,4);wr(16,1);wr(17,1);wr(32,77);
 rejected(0,16,0,4,2);rejected(0,16,16,4,2);
 rejected(62,16,32,4,2);rejected(0,63,32,4,2);
 rejected(0,16,63,4,2);rejected(0,16,32,1,2);
 copy_error(63,20,2);copy_error(0,1,3);
 rd(32,77);
 // Reset mid-operation: outputs from an interrupted job are not valid.
 @(negedge clk);input_base=0;weight_base=16;output_base=32;samples=4;taps=2;start=1;
 @(negedge clk);start=0;repeat(5)@(negedge clk);
 if(!busy)$fatal(1,"operation unexpectedly idle");
 rst=1;@(negedge clk);rst=0;
 if(busy || done || error)$fatal(1,"reset did not return idle");
 // Memory persists across reset; a new job must complete normally.
 @(negedge clk);start=1;@(negedge clk);start=0;
 while(!done)@(negedge clk);
 if(error)$fatal(1,"post-reset run failed");
 rd(32,3);rd(33,5);rd(34,7);
 $display("PASS descriptor faults, DMA faults, reset and recovery");$finish;
 end
 initial begin #60000;$fatal(1,"timeout");end
endmodule

