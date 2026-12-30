//-----------------------------------------------------------------------------
//
// File: OutputSERDES.v
// Author: Elod Gyorgy, Mihaita Nagy
// Original Project: HDMI output on 7-series Xilinx FPGA
// Date: 28 October 2014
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
// This module instantiates the Xilinx 7-series primitives necessary for
// serializing the TMDS data stream.
//
//-----------------------------------------------------------------------------


// Verilog-2001 translation of ../rgb2dvi/OutputSERDES.vhd.

`timescale 1ns / 1ps

module OutputSERDES #(
    parameter kParallelWidth = 10 // number of parallel bits
) (
    input  wire                      PixelClk,   // TMDS clock x1 (CLKDIV)
    input  wire                      SerialClk,  // TMDS clock x5 (CLK)

    // Encoded serial data
    output wire                      sDataOut_p,
    output wire                      sDataOut_n,

    // Encoded parallel data (raw)
    input  wire [kParallelWidth-1:0] pDataOut,

    input  wire                      aRst
);

wire       sDataOut, ocascade1, ocascade2;
wire [9:0] pDataOut_q;

// Differential output buffer for TMDS I/O standard
OBUFDS #(
    .IOSTANDARD ("TMDS_33")
) OutputBuffer (
    .O  (sDataOut_p),
    .OB (sDataOut_n),
    .I  (sDataOut)
);

// Serializer, 10:1 (5:1 DDR), master-slave cascaded
OSERDESE1 #(
    .DATA_RATE_OQ   ("DDR"),
    .DATA_RATE_TQ   ("SDR"),
    .DATA_WIDTH     (kParallelWidth),
    .SERDES_MODE    ("MASTER"),
    .TRISTATE_WIDTH (1)
) SerializerMaster (
    .OCBEXTEND    (),
    .OQ           (sDataOut),
    .OFB          (),
    .TQ           (),
    .TFB          (),
    .SHIFTOUT1    (),
    .SHIFTOUT2    (),
    .CLKPERF      (1'b0),
    .CLKPERFDELAY (1'b0),
    .ODV          (1'b0),
    .WC           (1'b0),
    .CLK          (SerialClk),
    .CLKDIV       (PixelClk),
    .D1           (pDataOut_q[9]),
    .D2           (pDataOut_q[8]),
    .D3           (pDataOut_q[7]),
    .D4           (pDataOut_q[6]),
    .D5           (pDataOut_q[5]),
    .D6           (pDataOut_q[4]),
    .TCE          (1'b0),
    .OCE          (1'b1),
    .RST          (aRst),
    .SHIFTIN1     (ocascade1),
    .SHIFTIN2     (ocascade2),
    .T1           (1'b0),
    .T2           (1'b0),
    .T3           (1'b0),
    .T4           (1'b0)
);

OSERDESE1 #(
    .DATA_RATE_OQ   ("DDR"),
    .DATA_RATE_TQ   ("SDR"),
    .DATA_WIDTH     (kParallelWidth),
    .SERDES_MODE    ("SLAVE"),
    .TRISTATE_WIDTH (1)
) SerializerSlave (
    .OCBEXTEND    (),
    .OQ           (),
    .OFB          (),
    .TQ           (),
    .TFB          (),
    .CLKPERF      (1'b0),
    .CLKPERFDELAY (1'b0),
    .ODV          (1'b0),
    .WC           (1'b0),
    .SHIFTOUT1    (ocascade1),
    .SHIFTOUT2    (ocascade2),
    .CLK          (SerialClk),
    .CLKDIV       (PixelClk),
    .D1           (1'b0),
    .D2           (1'b0),
    .D3           (pDataOut_q[3]),
    .D4           (pDataOut_q[2]),
    .D5           (pDataOut_q[1]),
    .D6           (pDataOut_q[0]),
    .TCE          (1'b0),
    .OCE          (1'b1),
    .RST          (aRst),
    .SHIFTIN1     (1'b0),
    .SHIFTIN2     (1'b0),
    .T1           (1'b0),
    .T2           (1'b0),
    .T3           (1'b0),
    .T4           (1'b0)
);

//-----------------------------------------------------------
// Concatenate the serdes inputs together. Keep the timesliced
// bits together, and placing the earliest bits on the right
// ie, if data comes in 0, 1, 2, 3, 4, 5, 6, 7, ...
// the output will be 3210, 7654, ...
//-----------------------------------------------------------
genvar slice_count;
generate
    for (slice_count = 0; slice_count < kParallelWidth; slice_count = slice_count + 1) begin : SliceOSERDES_q
        // DVI sends least significant bit first
        // OSERDESE1 sends D1 bit first
        assign pDataOut_q[10-slice_count-1] = pDataOut[slice_count];
    end
endgenerate

endmodule
