// Single-outstanding MMIO timer. Bus handshake occurs when req && ready.
module interval_timer (
    input  logic clk, rst,
    input  logic req, write,
    input  logic [3:0] addr,
    input  logic [31:0] wdata,
    input  logic [3:0] wstrb,
    output logic ready, error,
    output logic [31:0] rdata,
    output logic irq
);
    logic [31:0] count, compare;
    logic enabled, irq_enable, pending;
    logic decoded;
    assign ready = req;
    assign error = req && (!decoded || addr[1:0] != 0);
    assign irq = pending && irq_enable;
    always_comb begin
        decoded = 1'b1;
        rdata = 32'b0;
        case (addr)
            4'h0: rdata = {29'b0, pending, irq_enable, enabled};
            4'h4: rdata = count;
            4'h8: rdata = compare;
            default: decoded = 1'b0;
        endcase
    end
    always_ff @(posedge clk) begin
        if (rst) begin
            count <= 0;
            compare <= 0;
            enabled <= 0;
            irq_enable <= 0;
            pending <= 0;
        end else begin
            if (enabled) begin
                count <= count + 1'b1;
                if (count == compare) pending <= 1'b1;
            end
            if (req && write && !error) begin
                case (addr)
                    4'h0: if (wstrb[0]) begin
                        enabled <= wdata[0];
                        irq_enable <= wdata[1];
                        if (wdata[2]) pending <= 1'b0;
                    end
                    4'h4: for (integer i=0; i<4; i=i+1)
                        if (wstrb[i]) count[i*8 +: 8] <= wdata[i*8 +: 8];
                    4'h8: for (integer i=0; i<4; i=i+1)
                        if (wstrb[i]) compare[i*8 +: 8] <= wdata[i*8 +: 8];
                    default: ;
                endcase
            end
        end
    end
endmodule
