// OSERDESE1: behavioural output serializer (Virtex-6 / UG363 style), for simulation only.
//
// D1..D6 are captured on the rising edge of CLKDIV and shifted out on OQ, D1 first, one bit per
// CLK edge (DDR) or rising edge (SDR), starting at the first CLK edge later in simulation time
// than the capture. A coincident CLK/CLKDIV edge therefore gives the same alignment in every
// simulator, whatever order it applies them in.
//
// DATA_WIDTH 7..10 uses a master/slave pair: the master sends D1..D6, then the slave's D3..D6. The
// slave hands the master the bit of its next slot on SHIFTOUT1, one slot early. SHIFTOUT2 is always
// 0 and SHIFTIN2 is ignored.
//
// Not modelled: clock-to-out delay, CLKPERF/CLKPERFDELAY/ODV/WC (DDR3 write levelling), OCBEXTEND,
// and the tri-state serializer beyond "TQ follows T1 while TCE is high".
`timescale 1ps / 1ps

module OSERDESE1 #(
    parameter       DATA_RATE_OQ   = "DDR",
    parameter       DATA_RATE_TQ   = "DDR",
    parameter       DATA_WIDTH     = 4,
    parameter       DDR3_DATA      = 1,
    parameter       INIT_OQ        = 1'b0,
    parameter       INIT_TQ        = 1'b0,
    parameter       INTERFACE_TYPE = "DEFAULT",
    parameter       ODELAY_USED    = 0,
    parameter       SERDES_MODE    = "MASTER",
    parameter       SRVAL_OQ       = 1'b0,
    parameter       SRVAL_TQ       = 1'b0,
    parameter       TRISTATE_WIDTH = 4
) (
    output wire OCBEXTEND,
    output wire OFB,
    output wire OQ,
    output wire SHIFTOUT1,
    output wire SHIFTOUT2,
    output wire TFB,
    output wire TQ,
    input  wire CLK,
    input  wire CLKDIV,
    input  wire CLKPERF,
    input  wire CLKPERFDELAY,
    input  wire D1,
    input  wire D2,
    input  wire D3,
    input  wire D4,
    input  wire D5,
    input  wire D6,
    input  wire OCE,
    input  wire ODV,
    input  wire RST,
    input  wire SHIFTIN1,
    input  wire SHIFTIN2,
    input  wire T1,
    input  wire T2,
    input  wire T3,
    input  wire T4,
    input  wire TCE,
    input  wire WC
);

localparam IS_DDR   = (DATA_RATE_OQ == "DDR");
localparam IS_SLAVE = (SERDES_MODE == "SLAVE");

initial begin
    if (DATA_WIDTH < 2 || DATA_WIDTH > 10) begin
        $display("OSERDESE1: DATA_WIDTH %0d is not 2..10", DATA_WIDTH);
        $finish;
    end
    if (DATA_RATE_OQ != "DDR" && DATA_RATE_OQ != "SDR") begin
        $display("OSERDESE1: DATA_RATE_OQ must be DDR or SDR");
        $finish;
    end
end

reg oq_i, tq_i, so1_i;
initial begin oq_i = 1'b0; tq_i = 1'b0; so1_i = 1'b0; end

assign OQ        = oq_i;
assign OFB       = oq_i;
assign TQ        = tq_i;
assign TFB       = tq_i;
assign SHIFTOUT1 = so1_i;
assign SHIFTOUT2 = 1'b0;
assign OCBEXTEND = 1'b0;

// Tri-state path (minimal): TQ follows T1, registered on CLKDIV, while TCE is high.
always @(posedge CLKDIV or posedge RST)
    if (RST)
        tq_i <= INIT_TQ;
    else if (TCE)
        tq_i <= T1;

reg [0:9] nw;                   // word captured at CLKDIV
reg [0:9] w;                    // word being shifted out
reg       have_new, run;
reg       last_clk, last_clkdiv; // values at the previous activation, for edge detection
time      t_cap;
integer   idx;
initial begin
    nw = 10'd0; w = 10'd0; have_new = 1'b0; run = 1'b0; t_cap = 0; idx = 0;
    last_clk = 1'bx; last_clkdiv = 1'bx;
end

always @(CLK or CLKDIV or RST) begin
    if (RST === 1'b1) begin
        oq_i  <= INIT_OQ;
        so1_i <= 1'b0;
        have_new = 1'b0; run = 1'b0; idx = 0;
    end else begin
        // capture: slots 0..5 from D1..D6 (master), slots 6..9 from the slave's D3..D6
        if (last_clkdiv === 1'b0 && CLKDIV === 1'b1) begin
            if (IS_SLAVE) nw = {6'b000000, D3, D4, D5, D6};
            else          nw = {D1, D2, D3, D4, D5, D6, 4'b0000};
            have_new = 1'b1;
            t_cap    = $time;
        end

        // one serial slot per CLK edge (DDR) or per rising edge (SDR)
        if (CLK !== last_clk && OCE === 1'b1 &&
            (CLK === 1'b1 || (CLK === 1'b0 && IS_DDR))) begin
            if (!run || idx >= DATA_WIDTH) begin
                if (have_new && $time > t_cap) begin
                    w = nw; have_new = 1'b0; idx = 0; run = 1'b1;
                end else
                    run = 1'b0;
            end
            if (run) begin
                if (IS_SLAVE)
                    // hand the master the bit of its next slot (slots 6..9 are in the slave's word)
                    so1_i <= (idx + 1 < DATA_WIDTH) ? w[idx + 1] : 1'b0;
                else
                    oq_i <= (idx < 6) ? w[idx] : SHIFTIN1;
                idx = idx + 1;
            end
        end
    end
    last_clk    = CLK;
    last_clkdiv = CLKDIV;
end

endmodule
