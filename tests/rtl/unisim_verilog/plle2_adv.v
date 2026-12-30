// PLLE2_ADV: approximate behavioural clock generator, for simulation only.
// Output k runs at f_in * CLKFBOUT_MULT / (DIVCLK_DIVIDE * CLKOUTk_DIVIDE),
// with f_in measured on CLKIN1. The outputs start, and LOCKED rises, once 8 input periods have been
// measured after RST goes low. Phases, DRP, CLKIN2 and PWRDWN are not modelled.
`timescale 1ps / 1ps

module PLLE2_ADV #(
    parameter BANDWIDTH = "OPTIMIZED",
    parameter integer CLKFBOUT_MULT = 5,
    parameter real CLKFBOUT_PHASE = 0.0,
    parameter real CLKIN1_PERIOD = 0.0,
    parameter real CLKIN2_PERIOD = 0.0,
    parameter integer CLKOUT0_DIVIDE = 1,
    parameter real CLKOUT0_DUTY_CYCLE = 0.5,
    parameter real CLKOUT0_PHASE = 0.0,
    parameter integer CLKOUT1_DIVIDE = 1,
    parameter real CLKOUT1_DUTY_CYCLE = 0.5,
    parameter real CLKOUT1_PHASE = 0.0,
    parameter integer CLKOUT2_DIVIDE = 1,
    parameter real CLKOUT2_DUTY_CYCLE = 0.5,
    parameter real CLKOUT2_PHASE = 0.0,
    parameter integer CLKOUT3_DIVIDE = 1,
    parameter real CLKOUT3_DUTY_CYCLE = 0.5,
    parameter real CLKOUT3_PHASE = 0.0,
    parameter integer CLKOUT4_DIVIDE = 1,
    parameter real CLKOUT4_DUTY_CYCLE = 0.5,
    parameter real CLKOUT4_PHASE = 0.0,
    parameter integer CLKOUT5_DIVIDE = 1,
    parameter real CLKOUT5_DUTY_CYCLE = 0.5,
    parameter real CLKOUT5_PHASE = 0.0,
    parameter COMPENSATION = "ZHOLD",
    parameter integer DIVCLK_DIVIDE = 1,
    parameter real REF_JITTER1 = 0.0,
    parameter real REF_JITTER2 = 0.0,
    parameter STARTUP_WAIT = "FALSE"
) (
    output wire CLKFBOUT,
    output wire CLKOUT0,
    output wire CLKOUT1,
    output wire CLKOUT2,
    output wire CLKOUT3,
    output wire CLKOUT4,
    output wire CLKOUT5,
    output wire [15:0] DO,
    output wire DRDY,
    output wire LOCKED,
    input  wire CLKFBIN,
    input  wire CLKIN1,
    input  wire CLKIN2,
    input  wire CLKINSEL,
    input  wire DCLK,
    input  wire DEN,
    input  wire DWE,
    input  wire PWRDWN,
    input  wire RST,
    input  wire [6:0] DADDR,
    input  wire [15:0] DI
);

assign DO     = 16'd0;
assign DRDY   = 1'b0;

reg              locked_i;
reg              fb;
reg  [5:0]       clks;
time             t_in, last;
reg              have, last_clkin;
integer          n;
initial begin
    locked_i = 1'b0; fb = 1'b0; clks = 6'd0;
    t_in = 0; last = 0; have = 1'b0; last_clkin = 1'bx; n = 0;
end

assign LOCKED   = locked_i;
assign CLKFBOUT = fb;
assign CLKOUT0 = clks[0];
assign CLKOUT1 = clks[1];
assign CLKOUT2 = clks[2];
assign CLKOUT3 = clks[3];
assign CLKOUT4 = clks[4];
assign CLKOUT5 = clks[5];

// measure the input period
always @(CLKIN1) begin
    if (RST === 1'b1) begin
        have = 1'b0; n = 0; locked_i <= 1'b0;
    end else if (last_clkin === 1'b0 && CLKIN1 === 1'b1) begin
        if (have) begin
            t_in <= $time - last;
            n = n + 1;
            if (n >= 8) locked_i <= 1'b1;
        end
        last = $time; have = 1'b1;
    end
    last_clkin = CLKIN1;
end

// feedback and outputs: free-running once locked, restarted on each unlock
// (a real assigned to an integer rounds to nearest, as the VHDL conversion does)
always begin : fb_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in / ((1.0 * CLKFBOUT_MULT) / DIVCLK_DIVIDE);
    hi = p / 2;
    while (locked_i === 1'b1) begin
        fb = 1'b1; #(hi);
        fb = 1'b0; #(p - hi);
    end
end

always begin : clkout0_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in / ((1.0 * CLKFBOUT_MULT) / (DIVCLK_DIVIDE * CLKOUT0_DIVIDE));
    hi = p * CLKOUT0_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[0] = 1'b1; #(hi);
        clks[0] = 1'b0; #(p - hi);
    end
end

always begin : clkout1_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in / ((1.0 * CLKFBOUT_MULT) / (DIVCLK_DIVIDE * CLKOUT1_DIVIDE));
    hi = p * CLKOUT1_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[1] = 1'b1; #(hi);
        clks[1] = 1'b0; #(p - hi);
    end
end

always begin : clkout2_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in / ((1.0 * CLKFBOUT_MULT) / (DIVCLK_DIVIDE * CLKOUT2_DIVIDE));
    hi = p * CLKOUT2_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[2] = 1'b1; #(hi);
        clks[2] = 1'b0; #(p - hi);
    end
end

always begin : clkout3_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in / ((1.0 * CLKFBOUT_MULT) / (DIVCLK_DIVIDE * CLKOUT3_DIVIDE));
    hi = p * CLKOUT3_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[3] = 1'b1; #(hi);
        clks[3] = 1'b0; #(p - hi);
    end
end

always begin : clkout4_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in / ((1.0 * CLKFBOUT_MULT) / (DIVCLK_DIVIDE * CLKOUT4_DIVIDE));
    hi = p * CLKOUT4_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[4] = 1'b1; #(hi);
        clks[4] = 1'b0; #(p - hi);
    end
end

always begin : clkout5_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in / ((1.0 * CLKFBOUT_MULT) / (DIVCLK_DIVIDE * CLKOUT5_DIVIDE));
    hi = p * CLKOUT5_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[5] = 1'b1; #(hi);
        clks[5] = 1'b0; #(p - hi);
    end
end

endmodule
