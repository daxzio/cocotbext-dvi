// OBUFDS, BUFIO: ideal buffers (no delay, no I/O standard modelling).
`timescale 1ps / 1ps

module OBUFDS #(
    parameter CAPACITANCE = "DONT_CARE",
    parameter IOSTANDARD  = "DEFAULT",
    parameter SLEW        = "SLOW"
) (
    output wire O,
    output wire OB,
    input  wire I
);
assign O  = I;
assign OB = ~I;
endmodule

module BUFIO (
    output wire O,
    input  wire I
);
assign O = I;
endmodule
