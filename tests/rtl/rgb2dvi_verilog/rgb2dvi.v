
//-----------------------------------------------------------------------------
//
// File: rgb2dvi.v
// Author: Elod Gyorgy
// Original Project: HDMI input on 7-series Xilinx FPGA
// Date: 30 October 2014
//
//-----------------------------------------------------------------------------
// (c) 2014 Copyright Digilent Incorporated
// All Rights Reserved
//
// This program is free software; distributed under the terms of BSD 3-clause
// license ("Revised BSD License", "New BSD License", or "Modified BSD License")
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice, this
//    list of conditions and the following disclaimer.
// 2. Redistributions in binary form must reproduce the above copyright notice,
//    this list of conditions and the following disclaimer in the documentation
//    and/or other materials provided with the distribution.
// 3. Neither the name(s) of the above-listed copyright holder(s) nor the names
//    of its contributors may be used to endorse or promote products derived
//    from this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
// ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
//-----------------------------------------------------------------------------
//
// Purpose:
// This module connects to a top level DVI 1.0 source interface comprised of three
// TMDS data channels and one TMDS clock channel. It includes the necessary
// clock infrastructure (optional), encoding and serialization logic.
// On the input side it has 24-bit RGB video data bus, pixel clock and synchronization
// signals.
//
//-----------------------------------------------------------------------------

// Verilog-2001 translation of ../rgb2dvi/rgb2dvi.vhd.

`timescale 1ns / 1ps

// The VHDL boolean generics are 0/1 parameters here.
module rgb2dvi #(
    parameter kGenerateSerialClk = 1,
    parameter kClkPrimitive      = "PLL", // "MMCM" or "PLL" to instantiate, if kGenerateSerialClk true
    parameter kClkRange          = 1,     // MULT_F = kClkRange*5 (choose >=120MHz=1, >=60MHz=2, >=40MHz=3)
    parameter kRstActiveHigh     = 1,     // true, if active-high; false, if active-low
    parameter kD0Swap            = 0,     // P/N Swap Options
    parameter kD1Swap            = 0,
    parameter kD2Swap            = 0,
    parameter kClkSwap           = 0
) (
    // DVI 1.0 TMDS video interface
    output wire        TMDS_Clk_p,
    output wire        TMDS_Clk_n,
    output wire [2:0]  TMDS_Data_p,
    output wire [2:0]  TMDS_Data_n,

    // Auxiliary signals
    input  wire        aRst,   // asynchronous reset; must be reset when RefClk is not within spec
    input  wire        aRst_n, // asynchronous reset; must be reset when RefClk is not within spec

    // Video in
    input  wire [23:0] vid_pData,
    input  wire        vid_pVDE,
    input  wire        vid_pHSync,
    input  wire        vid_pVSync,
    input  wire        PixelClk, // pixel-clock recovered from the DVI interface

    input  wire        SerialClk // 5x PixelClk
);

wire [7:0] pDataOut      [2:0];
wire [9:0] pDataOutRaw   [2:0];
wire [9:0] pDataOutRaw_q [2:0];
wire [2:0] pVde, pC0, pC1;
wire       aRst_int;
wire       PixelClkIO, SerialClkIO, aRstLck, pRstLck;
wire [9:0] pClkOut;

generate
if (kRstActiveHigh) begin : ResetActiveHigh
    assign aRst_int = aRst;
end else begin : ResetActiveLow
    assign aRst_int = ~aRst_n;
end

// Generate SerialClk internally?
if (kGenerateSerialClk) begin : ClockGenInternal
    wire aPixelClkLckd;
    ClockGen #(
        .kClkRange     (kClkRange),    // MULT_F = kClkRange*5 (choose >=120MHz=1, >=60MHz=2, >=40MHz=3, >=30MHz=4, >=25MHz=5
        .kClkPrimitive (kClkPrimitive) // "MMCM" or "PLL" to instantiate, if kGenerateSerialClk true
    ) ClockGenX (
        .PixelClkIn  (PixelClk),
        .PixelClkOut (PixelClkIO),
        .SerialClk   (SerialClkIO),
        .aRst        (aRst_int),
        .aLocked     (aPixelClkLckd)
    );
    // TODO revise this
    assign aRstLck = ~aPixelClkLckd;
end else begin : ClockGenExternal
    assign PixelClkIO  = PixelClk;
    assign SerialClkIO = SerialClk;
    assign aRstLck     = aRst_int;
end
endgenerate

// We need a reset bridge to use the asynchronous aLocked signal to reset our circuitry
// and decrease the chance of metastability. The signal pLockLostRst can be used as
// asynchronous reset for any flip-flop in the PixelClk domain, since it will be de-asserted
// synchronously.
ResetBridge #(
    .kPolarity (1'b1)
) LockLostReset (
    .aRst   (aRstLck),
    .OutClk (PixelClk),
    .oRst   (pRstLck)
);

// Clock needs no encoding, send a pulse
OutputSERDES #(
    .kParallelWidth (10) // TMDS uses 1:10 serialization
) ClockSerializer (
    .PixelClk   (PixelClkIO),
    .SerialClk  (SerialClkIO),
    .sDataOut_p (TMDS_Clk_p),
    .sDataOut_n (TMDS_Clk_n),
    // Encoded parallel data (raw)
    .pDataOut   (pClkOut),
    .aRst       (pRstLck)
);

genvar i;
generate
for (i = 0; i < 3; i = i + 1) begin : DataEncoders
    TMDS_Encoder DataEncoder (
        .PixelClk    (PixelClk),
        .SerialClk   (SerialClk),
        .pDataOutRaw (pDataOutRaw[i]),
        .aRst        (pRstLck),
        .pDataOut    (pDataOut[i]),
        .pC0         (pC0[i]),
        .pC1         (pC1[i]),
        .pVde        (pVde[i])
    );
    OutputSERDES #(
        .kParallelWidth (10) // TMDS uses 1:10 serialization
    ) DataSerializer (
        .PixelClk   (PixelClkIO),
        .SerialClk  (SerialClkIO),
        .sDataOut_p (TMDS_Data_p[i]),
        .sDataOut_n (TMDS_Data_n[i]),
        // Encoded parallel data (raw)
        .pDataOut   (pDataOutRaw_q[i]),
        .aRst       (pRstLck)
    );
end
endgenerate

// Swap each bit
assign pDataOutRaw_q[0] = kD0Swap ? ~pDataOutRaw[0] : pDataOutRaw[0];
assign pDataOutRaw_q[1] = kD1Swap ? ~pDataOutRaw[1] : pDataOutRaw[1];
assign pDataOutRaw_q[2] = kD2Swap ? ~pDataOutRaw[2] : pDataOutRaw[2];
assign pClkOut          = kClkSwap ? 10'b0000011111 : 10'b1111100000;

// DVI Output conform DVI 1.0
// except that it sends blank pixel during blanking
// for some reason vid_data is packed in RBG order
assign pDataOut[2] = vid_pData[23:16]; // red is channel 2
assign pDataOut[1] = vid_pData[7:0];   // green is channel 1
assign pDataOut[0] = vid_pData[15:8];  // blue is channel 0
assign pC0[2:1]    = 2'b00;            // default is low for control signals
assign pC1[2:1]    = 2'b00;            // default is low for control signals
assign pC0[0]      = vid_pHSync;       // channel 0 carries control signals too
assign pC1[0]      = vid_pVSync;       // channel 0 carries control signals too
assign pVde        = {vid_pVDE, vid_pVDE, vid_pVDE}; // all of them are either active or blanking at once

endmodule
