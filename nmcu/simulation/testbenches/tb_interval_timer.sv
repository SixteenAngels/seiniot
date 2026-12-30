module tb_interval_timer;
    logic clk=0, rst=1, req=0, write=0;
    logic [3:0] addr=0, wstrb=0;
    logic [31:0] wdata=0, rdata;
    logic ready, error, irq;
    always #5 clk=~clk;
    interval_timer dut(.*);
    task automatic store(input [3:0] a, input [31:0] d, input [3:0] s);
        @(negedge clk); req=1; write=1; addr=a; wdata=d; wstrb=s;
        #1; if (!ready || error) $fatal(1,"store rejected");
        @(negedge clk); req=0; write=0;
    endtask
    task automatic loadcheck(input [3:0] a, input [31:0] expected);
        @(negedge clk); req=1; write=0; addr=a;
        #1; if (!ready || error || rdata !== expected) $fatal(1,"read mismatch");
        @(negedge clk); req=0;
    endtask
    initial begin
        repeat (2) @(negedge clk); rst=0;
        loadcheck(4,0); loadcheck(8,0);
        store(8,32'h11223344,4'b1111);
        store(8,32'h0000aa00,4'b0010);
        loadcheck(8,32'h1122aa44);
        store(8,2,4'b1111);
        store(0,3,4'b0001);
        repeat (4) @(negedge clk);
        if (!irq) $fatal(1,"timer interrupt missing");
        store(0,4,4'b0001);
        if (irq) $fatal(1,"interrupt clear failed");
        loadcheck(0,0);
        @(negedge clk); req=1; addr=12;
        #1; if (!ready || !error) $fatal(1,"bad address accepted");
        req=0;
        $display("PASS interval timer"); $finish;
    end
    initial begin #2000; $fatal(1,"timeout"); end
endmodule
