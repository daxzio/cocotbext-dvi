//--------------------------------------------------------------------------------
// Company:
// Engineer:
//
// Create Date: 11/03/2014 06:27:16 PM
// Design Name:
// Module Name: ClockGen - Behavioral
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//--------------------------------------------------------------------------------


// Verilog-2001 translation of ../rgb2dvi/ClockGen.vhd.

`timescale 1ns / 1ps

module ClockGen #(
    parameter kClkRange     = 1,     // MULT_F = kClkRange*5 (choose >=120MHz=1, >=60MHz=2, >=40MHz=3, >=30MHz=4, >=25MHz=5
    parameter kClkPrimitive = "MMCM" // "MMCM" or "PLL" to instantiate, if kGenerateSerialClk true
) (
    input  wire PixelClkIn,
    output wire PixelClkOut,
    output wire SerialClk,
    input  wire aRst,
    output wire aLocked
);

(* CLOCK_BUFFER_TYPE = "NONE" *) wire PixelClkInX1;
(* CLOCK_BUFFER_TYPE = "NONE" *) wire PixelClkInX5;
wire       FeedbackClkIn, FeedbackClkOut;
wire       aLocked_int, pLocked, pRst;
reg        pLockWasLost, pLockGained;
reg  [2:0] pLocked_q;
initial pLocked_q = 3'b111;

// We need a reset bridge to use the asynchronous aRst signal to reset our circuitry
// and decrease the chance of metastability. The signal pRst can be used as
// asynchronous reset for any flip-flop in the PixelClkIn domain, since it will be de-asserted
// synchronously.
ResetBridge #(
    .kPolarity (1'b1)
) LockLostReset (
    .aRst   (aRst),
    .OutClk (PixelClkIn),
    .oRst   (pRst)
);

SyncAsync PLL_LockSyncAsync (
    .aReset (1'b0),
    .aIn    (aLocked_int),
    .OutClk (PixelClkIn),
    .oOut   (pLocked)
);

// PLL_LockLostDetect
always @(posedge PixelClkIn or posedge pRst)
    if (pRst) begin
        pLocked_q    <= 3'b000;
        pLockWasLost <= 1'b1;
        pLockGained  <= 1'b0;
    end else begin
        pLocked_q    <= {pLocked_q[1:0], pLocked};
        pLockWasLost <= (~pLocked_q[0] | ~pLocked_q[1]) & pLocked_q[2]; // two-pulse
        pLockGained  <= pLocked_q[0] & ~pLocked_q[1];
    end

// The TMDS Clk channel carries a character-rate frequency reference. A 5x fast clock and
// a 1x slow clock are generated below with an MMCME2_ADV/PLLE2_ADV. See ClockGen.vhd for
// the notes on VCO limits and on the MMCM+BUFIO+BUFR combination.
generate
if (kClkPrimitive == "MMCM") begin : GenMMCM
    MMCME2_ADV #(
        .BANDWIDTH            ("OPTIMIZED"),
        .CLKOUT4_CASCADE      ("FALSE"),
        .COMPENSATION         ("ZHOLD"),
        .STARTUP_WAIT         ("FALSE"),
        .DIVCLK_DIVIDE        (1),
        .CLKFBOUT_MULT_F      (kClkRange * 5.0),
        .CLKFBOUT_PHASE       (0.000),
        .CLKFBOUT_USE_FINE_PS ("FALSE"),
        .CLKOUT0_DIVIDE_F     (kClkRange * 1.0),
        .CLKOUT0_PHASE        (0.000),
        .CLKOUT0_DUTY_CYCLE   (0.500),
        .CLKOUT0_USE_FINE_PS  ("FALSE"),
        .CLKOUT1_DIVIDE       (kClkRange * 5),
        .CLKOUT1_DUTY_CYCLE   (0.5),
        .CLKOUT1_PHASE        (0.0),
        .CLKOUT1_USE_FINE_PS  ("FALSE"),
        .CLKIN1_PERIOD        (kClkRange * 6.0),
        .REF_JITTER1          (0.010)
    ) DVI_ClkGenerator (
        // Output clocks
        .CLKFBOUT     (FeedbackClkOut),
        .CLKFBOUTB    (),
        .CLKOUT0      (PixelClkInX5),
        .CLKOUT0B     (),
        .CLKOUT1      (PixelClkInX1),
        .CLKOUT1B     (),
        .CLKOUT2      (),
        .CLKOUT2B     (),
        .CLKOUT3      (),
        .CLKOUT3B     (),
        .CLKOUT4      (),
        .CLKOUT5      (),
        .CLKOUT6      (),
        // Input clock control
        .CLKFBIN      (FeedbackClkIn),
        .CLKIN1       (PixelClkIn),
        .CLKIN2       (1'b0),
        // Tied to always select the primary input clock
        .CLKINSEL     (1'b1),
        // Ports for dynamic reconfiguration
        .DADDR        (7'd0),
        .DCLK         (1'b0),
        .DEN          (1'b0),
        .DI           (16'd0),
        .DO           (),
        .DRDY         (),
        .DWE          (1'b0),
        // Ports for dynamic phase shift
        .PSCLK        (1'b0),
        .PSEN         (1'b0),
        .PSINCDEC     (1'b0),
        .PSDONE       (),
        // Other control and status signals
        .LOCKED       (aLocked_int),
        .CLKINSTOPPED (),
        .CLKFBSTOPPED (),
        .PWRDWN       (1'b0),
        .RST          (pLockWasLost)
    );

    // MMCM is able to drive BUFIO, which is the fastest buffer available
    // 5x fast serial clock
    BUFIO SerialClkBuffer (
        .O (SerialClk),
        .I (PixelClkInX5)
    );
    // 1x slow parallel clock
    BUFR #(
        .BUFR_DIVIDE ("5"),
        .SIM_DEVICE  ("7SERIES")
    ) PixelClkBuffer (
        .O   (PixelClkOut),
        .CE  (1'b1),
        .CLR (pLockGained),
        .I   (PixelClkInX5)
    );
    // Adding a divide-by-one BUFR in the feedback will de-skew SerialClk and PixelClkOut
    // resulting in better timing
    BUFR #(
        .BUFR_DIVIDE ("1"),
        .SIM_DEVICE  ("7SERIES")
    ) Deskew (
        .O   (FeedbackClkIn),
        .CE  (1'b1),
        .CLR (1'b0),
        .I   (FeedbackClkOut)
    );

    assign aLocked = aLocked_int;
end else begin : GenPLL
    PLLE2_ADV #(
        .BANDWIDTH          ("OPTIMIZED"),
        .CLKFBOUT_MULT      ((kClkRange + 1) * 5),
        .CLKFBOUT_PHASE     (0.000),
        .CLKIN1_PERIOD      (kClkRange * 6.25),
        .COMPENSATION       ("ZHOLD"),
        .DIVCLK_DIVIDE      (1),
        .REF_JITTER1        (0.010),
        .STARTUP_WAIT       ("FALSE"),
        .CLKOUT0_DIVIDE     ((kClkRange + 1) * 1),
        .CLKOUT0_PHASE      (0.000),
        .CLKOUT0_DUTY_CYCLE (0.500),
        .CLKOUT1_DIVIDE     ((kClkRange + 1) * 5),
        .CLKOUT1_DUTY_CYCLE (0.5),
        .CLKOUT1_PHASE      (0.0)
    ) DVI_ClkGenerator (
        // Output clocks
        .CLKFBOUT (FeedbackClkOut),
        .CLKOUT0  (PixelClkInX5),
        .CLKOUT1  (PixelClkInX1),
        .CLKOUT2  (),
        .CLKOUT3  (),
        .CLKOUT4  (),
        .CLKOUT5  (),
        // Input clock control
        .CLKFBIN  (FeedbackClkIn),
        .CLKIN1   (PixelClkIn),
        .CLKIN2   (1'b0),
        // Tied to always select the primary input clock
        .CLKINSEL (1'b1),
        // Ports for dynamic reconfiguration
        .DADDR    (7'd0),
        .DCLK     (1'b0),
        .DEN      (1'b0),
        .DI       (16'd0),
        .DO       (),
        .DRDY     (),
        .DWE      (1'b0),
        // Other control and status signals
        .LOCKED   (aLocked_int),
        .PWRDWN   (1'b0),
        .RST      (pLockWasLost)
    );

    // No buffering used
    // These clocks will only drive the OSERDESE1 primitives
    assign SerialClk     = PixelClkInX5;
    assign PixelClkOut   = PixelClkInX1;
    assign FeedbackClkIn = FeedbackClkOut;
    assign aLocked       = aLocked_int;
end
endgenerate

endmodule
