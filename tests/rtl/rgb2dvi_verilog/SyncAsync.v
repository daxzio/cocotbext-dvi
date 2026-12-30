//-----------------------------------------------------------------------------
//
// File: SyncAsync.v
// Author: Elod Gyorgy
// Original Project: HDMI input on 7-series Xilinx FPGA
// Date: 15 December 2017
//
//-----------------------------------------------------------------------------
//MIT License
//
//Copyright (c) 2016 Digilent
//
//Permission is hereby granted, free of charge, to any person obtaining a copy
//of this software and associated documentation files (the "Software"), to deal
//in the Software without restriction, including without limitation the rights
//to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//copies of the Software, and to permit persons to whom the Software is
//furnished to do so, subject to the following conditions:
//
//The above copyright notice and this permission notice shall be included in all
//copies or substantial portions of the Software.
//
//THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//SOFTWARE.
//
//-----------------------------------------------------------------------------
//
// Purpose:
// This module synchronizes the asynchronous signal (aIn) with the OutClk clock
// domain and provides it on oOut. The number of FFs in the synchronizer chain
// can be configured with kStages. The reset value for oOut can be configured
// with kResetTo. The asynchronous reset (aReset) is always active-high.
//
//-----------------------------------------------------------------------------


// Verilog-2001 translation of ../rgb2dvi/SyncAsync.vhd.

`timescale 1ns / 1ps

module SyncAsync #(
    parameter       kResetTo       = 1'b0, // value when reset and upon init
    parameter       kStages        = 2,    // double sync by default
    parameter       kResetPolarity = 1'b1  // aReset active-high by default
) (
    input  wire aReset, // active-high/active-low asynchronous reset
    input  wire aIn,
    input  wire OutClk,
    output wire oOut
);

(* ASYNC_REG = "TRUE" *) reg [kStages-1:0] oSyncStages;
initial oSyncStages = {kStages{kResetTo}};

// The reset polarity is a parameter, so the edge is taken from the decoded level.
wire aResetActive = (aReset == kResetPolarity);

always @(posedge OutClk or posedge aResetActive)
    if (aResetActive)
        oSyncStages <= {kStages{kResetTo}};
    else
        oSyncStages <= {oSyncStages[kStages-2:0], aIn};

assign oOut = oSyncStages[kStages-1];

endmodule
