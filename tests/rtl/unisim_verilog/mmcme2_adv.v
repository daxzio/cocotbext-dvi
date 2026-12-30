// MMCME2_ADV: approximate behavioural clock generator, for simulation only.
// Output k runs at f_in * CLKFBOUT_MULT_F / (DIVCLK_DIVIDE * CLKOUTk_DIVIDE),
// with f_in measured on CLKIN1. The outputs start, and LOCKED rises, once 8 input periods have been
// measured after RST goes low. Phases, DRP, CLKIN2 and PWRDWN are not modelled.
`timescale 1ps / 1ps

module MMCME2_ADV #(
    parameter BANDWIDTH = "OPTIMIZED",
    parameter real CLKFBOUT_MULT_F = 5.0,
    parameter real CLKFBOUT_PHASE = 0.0,
    parameter CLKFBOUT_USE_FINE_PS = "FALSE",
    parameter real CLKIN1_PERIOD = 0.0,
    parameter real CLKIN2_PERIOD = 0.0,
    parameter real CLKOUT0_DIVIDE_F = 1.0,
    parameter real CLKOUT0_DUTY_CYCLE = 0.5,
    parameter real CLKOUT0_PHASE = 0.0,
    parameter CLKOUT0_USE_FINE_PS = "FALSE",
    parameter integer CLKOUT1_DIVIDE = 1,
    parameter real CLKOUT1_DUTY_CYCLE = 0.5,
    parameter real CLKOUT1_PHASE = 0.0,
    parameter CLKOUT1_USE_FINE_PS = "FALSE",
    parameter integer CLKOUT2_DIVIDE = 1,
    parameter real CLKOUT2_DUTY_CYCLE = 0.5,
    parameter real CLKOUT2_PHASE = 0.0,
    parameter CLKOUT2_USE_FINE_PS = "FALSE",
    parameter integer CLKOUT3_DIVIDE = 1,
    parameter real CLKOUT3_DUTY_CYCLE = 0.5,
    parameter real CLKOUT3_PHASE = 0.0,
    parameter CLKOUT3_USE_FINE_PS = "FALSE",
    parameter integer CLKOUT4_DIVIDE = 1,
    parameter real CLKOUT4_DUTY_CYCLE = 0.5,
    parameter real CLKOUT4_PHASE = 0.0,
    parameter CLKOUT4_USE_FINE_PS = "FALSE",
    parameter integer CLKOUT5_DIVIDE = 1,
    parameter real CLKOUT5_DUTY_CYCLE = 0.5,
    parameter real CLKOUT5_PHASE = 0.0,
    parameter CLKOUT5_USE_FINE_PS = "FALSE",
    parameter integer CLKOUT6_DIVIDE = 1,
    parameter real CLKOUT6_DUTY_CYCLE = 0.5,
    parameter real CLKOUT6_PHASE = 0.0,
    parameter CLKOUT6_USE_FINE_PS = "FALSE",
    parameter CLKOUT4_CASCADE = "FALSE",
    parameter COMPENSATION = "ZHOLD",
    parameter integer DIVCLK_DIVIDE = 1,
    parameter real REF_JITTER1 = 0.0,
    parameter real REF_JITTER2 = 0.0,
    parameter STARTUP_WAIT = "FALSE"
) (
    output wire CLKFBOUT,
    output wire CLKFBOUTB,
    output wire CLKOUT0,
    output wire CLKOUT0B,
    output wire CLKOUT1,
    output wire CLKOUT1B,
    output wire CLKOUT2,
    output wire CLKOUT2B,
    output wire CLKOUT3,
    output wire CLKOUT3B,
    output wire CLKOUT4,
    output wire CLKOUT5,
    output wire CLKOUT6,
    output wire CLKFBSTOPPED,
    output wire CLKINSTOPPED,
    output wire PSDONE,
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
    input  wire PSCLK,
    input  wire PSEN,
    input  wire PSINCDEC,
    input  wire [6:0] DADDR,
    input  wire [15:0] DI
);

assign DO     = 16'd0;
assign DRDY   = 1'b0;
assign PSDONE = 1'b0;
assign CLKFBSTOPPED = 1'b0;
assign CLKINSTOPPED = 1'b0;

reg              locked_i;
reg              fb;
reg  [6:0]       clks;
time             t_in, last;
reg              have, last_clkin;
integer          n;
initial begin
    locked_i = 1'b0; fb = 1'b0; clks = 7'd0;
    t_in = 0; last = 0; have = 1'b0; last_clkin = 1'bx; n = 0;
end

assign LOCKED   = locked_i;
assign CLKFBOUT = fb;
assign CLKFBOUTB = ~fb;
assign CLKOUT0 = clks[0];
assign CLKOUT0B = ~clks[0];
assign CLKOUT1 = clks[1];
assign CLKOUT1B = ~clks[1];
assign CLKOUT2 = clks[2];
assign CLKOUT2B = ~clks[2];
assign CLKOUT3 = clks[3];
assign CLKOUT3B = ~clks[3];
assign CLKOUT4 = clks[4];
assign CLKOUT5 = clks[5];
assign CLKOUT6 = clks[6];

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
    p  = t_in / CLKFBOUT_MULT_F;
    p  = p * (1.0 * DIVCLK_DIVIDE);
    hi = p / 2;
    while (locked_i === 1'b1) begin
        fb = 1'b1; #(hi);
        fb = 1'b0; #(p - hi);
    end
end

always begin : clkout0_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in * (CLKOUT0_DIVIDE_F * (1.0 * DIVCLK_DIVIDE)) / CLKFBOUT_MULT_F;
    hi = p * CLKOUT0_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[0] = 1'b1; #(hi);
        clks[0] = 1'b0; #(p - hi);
    end
end

always begin : clkout1_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in * (CLKOUT1_DIVIDE * (1.0 * DIVCLK_DIVIDE)) / CLKFBOUT_MULT_F;
    hi = p * CLKOUT1_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[1] = 1'b1; #(hi);
        clks[1] = 1'b0; #(p - hi);
    end
end

always begin : clkout2_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in * (CLKOUT2_DIVIDE * (1.0 * DIVCLK_DIVIDE)) / CLKFBOUT_MULT_F;
    hi = p * CLKOUT2_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[2] = 1'b1; #(hi);
        clks[2] = 1'b0; #(p - hi);
    end
end

always begin : clkout3_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in * (CLKOUT3_DIVIDE * (1.0 * DIVCLK_DIVIDE)) / CLKFBOUT_MULT_F;
    hi = p * CLKOUT3_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[3] = 1'b1; #(hi);
        clks[3] = 1'b0; #(p - hi);
    end
end

always begin : clkout4_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in * (CLKOUT4_DIVIDE * (1.0 * DIVCLK_DIVIDE)) / CLKFBOUT_MULT_F;
    hi = p * CLKOUT4_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[4] = 1'b1; #(hi);
        clks[4] = 1'b0; #(p - hi);
    end
end

always begin : clkout5_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in * (CLKOUT5_DIVIDE * (1.0 * DIVCLK_DIVIDE)) / CLKFBOUT_MULT_F;
    hi = p * CLKOUT5_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[5] = 1'b1; #(hi);
        clks[5] = 1'b0; #(p - hi);
    end
end

always begin : clkout6_gen
    integer p, hi;
    @(posedge locked_i);
    p  = t_in * (CLKOUT6_DIVIDE * (1.0 * DIVCLK_DIVIDE)) / CLKFBOUT_MULT_F;
    hi = p * CLKOUT6_DUTY_CYCLE;
    while (locked_i === 1'b1) begin
        clks[6] = 1'b1; #(hi);
        clks[6] = 1'b0; #(p - hi);
    end
end

endmodule
