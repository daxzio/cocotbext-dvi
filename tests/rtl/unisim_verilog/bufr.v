// BUFR: regional clock buffer with a divider. BUFR_DIVIDE is "BYPASS" or "1".."8".
// Behavioural, for simulation only. BYPASS and "1" pass the clock; N>1 divides it by N
// (high for N/2 input cycles, rounded down). CLR (asynchronous) holds the output low and restarts
// the count; CE gates the divider.
`timescale 1ps / 1ps

module BUFR #(
    parameter BUFR_DIVIDE = "BYPASS",
    parameter SIM_DEVICE  = "VIRTEX4"
) (
    output wire O,
    input  wire CE,
    input  wire CLR,
    input  wire I
);

localparam integer N = (BUFR_DIVIDE == "BYPASS") ? 1 :
                       (BUFR_DIVIDE == "1") ? 1 : (BUFR_DIVIDE == "2") ? 2 :
                       (BUFR_DIVIDE == "3") ? 3 : (BUFR_DIVIDE == "4") ? 4 :
                       (BUFR_DIVIDE == "5") ? 5 : (BUFR_DIVIDE == "6") ? 6 :
                       (BUFR_DIVIDE == "7") ? 7 : (BUFR_DIVIDE == "8") ? 8 : 0;

initial if (N == 0) begin
    $display("BUFR: BUFR_DIVIDE \"%0s\" is not BYPASS or 1..8", BUFR_DIVIDE);
    $finish;
end

generate
if (N <= 1) begin : pass
    assign O = I;
end else begin : div
    reg       o_div;
    reg [2:0] cnt;
    initial begin o_div = 1'b0; cnt = 3'd0; end
    assign O = o_div;
    always @(posedge I or posedge CLR)
        if (CLR) begin
            cnt   <= 3'd0;
            o_div <= 1'b0;
        end else if (CE) begin
            if (cnt == 0)     o_div <= 1'b1;
            if (cnt == N / 2) o_div <= 1'b0;
            if (cnt == N - 1) cnt <= 3'd0;
            else              cnt <= cnt + 3'd1;
        end
end
endgenerate

endmodule
