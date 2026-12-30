//-----------------------------------------------------------------------------
//
// File: TMDS_Encoder.v
// Author: Elod Gyorgy
// Original Project: HDMI output on 7-series Xilinx FPGA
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
// This module implements the encoding algorithm outlined in the
// DVI 1.0 specifications and instantiates the serializer block. The 8-bit data
// and 3 control signals are encoded and transmitted over the data channel.
// The sDataOut_p/n ports must connect to top-level ports.
//
//-----------------------------------------------------------------------------


// Verilog-2001 translation of ../rgb2dvi/TMDS_Encoder.vhd.

`timescale 1ns / 1ps

module TMDS_Encoder (
    input  wire       PixelClk,  // Recovered TMDS clock x1 (CLKDIV)
    input  wire       SerialClk, // Recovered TMDS clock x5 (CLK)
    input  wire       aRst,      // asynchronous reset; must be reset when PixelClk/SerialClk is not within spec

    // Encoded parallel data
    output reg  [9:0] pDataOutRaw,

    // Unencoded parallel data
    input  wire [7:0] pDataOut,
    input  wire       pC0,
    input  wire       pC1,
    input  wire       pVde
);

// DVI control tokens (package DVI_Constants in the VHDL)
localparam [9:0] kCtlTkn0 = 10'b1101010100;
localparam [9:0] kCtlTkn1 = 10'b0010101011;
localparam [9:0] kCtlTkn2 = 10'b0101010100;
localparam [9:0] kCtlTkn3 = 10'b1010101011;

reg         [7:0] pDataOut_1;
reg         [8:0] q_m_1, q_m_2;
wire        [8:0] q_m_xor_1, q_m_xnor_1;
reg         [9:0] control_token_2, q_out_2;
reg         [3:0] n1d_1, n1q_m_2, n0q_m_2; // range 0-8
wire        [3:0] n1q_m_1;
wire signed [4:0] dc_bias_2;               // range -8 - +8 + sign
reg  signed [4:0] cnt_t_3, cnt_t_2;
reg               pC0_1, pC1_1, pVde_1, pC0_2, pC1_2, pVde_2;
reg               cond_not_balanced_2, cond_balanced_2;

initial cnt_t_3 = 5'sd0;

function [3:0] sum_bits(input [7:0] u);
    integer i;
    begin
        sum_bits = 4'd0;
        for (i = 0; i < 8; i = i + 1)
            sum_bits = sum_bits + {3'b000, u[i]};
    end
endfunction

//--------------------------------------------------------------------------------
// DVI 1.0 Specs Figure 3-5
// Pipeline stage 1, minimise transitions
//--------------------------------------------------------------------------------
always @(posedge PixelClk) begin
    pVde_1     <= pVde;

    n1d_1      <= sum_bits(pDataOut);
    pDataOut_1 <= pDataOut; // insert data into the pipeline
    pC0_1      <= pC0;      // insert control into the pipeline
    pC1_1      <= pC1;
end

//--------------------------------------------------------------------------------
// Choose one of the two encoding options based on n1d_1
//--------------------------------------------------------------------------------
genvar i;
assign q_m_xor_1[0]  = pDataOut_1[0];
assign q_m_xnor_1[0] = pDataOut_1[0];
generate
    for (i = 1; i < 8; i = i + 1) begin : encode
        assign q_m_xor_1[i]  = q_m_xor_1[i-1] ^ pDataOut_1[i];
        assign q_m_xnor_1[i] = ~(q_m_xnor_1[i-1] ^ pDataOut_1[i]);
    end
endgenerate
assign q_m_xor_1[8]  = 1'b1;
assign q_m_xnor_1[8] = 1'b0;

always @*
    if (n1d_1 > 4'd4 || (n1d_1 == 4'd4 && pDataOut_1[0] == 1'b0))
        q_m_1 = q_m_xnor_1;
    else
        q_m_1 = q_m_xor_1;

assign n1q_m_1 = sum_bits(q_m_1[7:0]);

//--------------------------------------------------------------------------------
// Pipeline stage 2, balance DC
//--------------------------------------------------------------------------------
always @(posedge PixelClk) begin
    n1q_m_2 <= n1q_m_1;
    n0q_m_2 <= 4'd8 - n1q_m_1;
    q_m_2   <= q_m_1;
    pC0_2   <= pC0_1;
    pC1_2   <= pC1_1;
    pVde_2  <= pVde_1;
end

// Conditions are if/else, not ?:, so an unknown condition takes the else branch as in VHDL.
always @* begin
    if (cnt_t_3 == 5'sd0 || n1q_m_2 == 4'd4)           // DC balanced output
        cond_balanced_2 = 1'b1;
    else
        cond_balanced_2 = 1'b0;

    if ((cnt_t_3 > 5'sd0 && n1q_m_2 > 4'd4) ||         // too many 1's
        (cnt_t_3 < 5'sd0 && n1q_m_2 < 4'd4))           // too many 0's
        cond_not_balanced_2 = 1'b1;
    else
        cond_not_balanced_2 = 1'b0;
end

always @*
    if (pC1_2 == 1'b0 && pC0_2 == 1'b0)
        control_token_2 = kCtlTkn0;
    else if (pC1_2 == 1'b0 && pC0_2 == 1'b1)
        control_token_2 = kCtlTkn1;
    else if (pC1_2 == 1'b1 && pC0_2 == 1'b0)
        control_token_2 = kCtlTkn2;
    else
        control_token_2 = kCtlTkn3;

always @*
    if (pVde_2 == 1'b0)                                    // control period
        q_out_2 = control_token_2;
    else if (cond_balanced_2 == 1'b1 && q_m_2[8] == 1'b0)
        q_out_2 = {~q_m_2[8], q_m_2[8], ~q_m_2[7:0]};
    else if (cond_balanced_2 == 1'b1 && q_m_2[8] == 1'b1)
        q_out_2 = {~q_m_2[8], q_m_2[8], q_m_2[7:0]};
    else if (cond_not_balanced_2 == 1'b1)
        q_out_2 = {1'b1, q_m_2[8], ~q_m_2[7:0]};
    else
        q_out_2 = {1'b0, q_m_2[8], q_m_2[7:0]};            // DC balanced

assign dc_bias_2 = $signed({1'b0, n0q_m_2}) - $signed({1'b0, n1q_m_2});

always @*
    if (pVde_2 == 1'b0)                                    // control period
        cnt_t_2 = 5'sd0;
    else if (cond_balanced_2 == 1'b1 && q_m_2[8] == 1'b0)
        cnt_t_2 = cnt_t_3 + dc_bias_2;
    else if (cond_balanced_2 == 1'b1 && q_m_2[8] == 1'b1)
        cnt_t_2 = cnt_t_3 - dc_bias_2;
    else if (cond_not_balanced_2 == 1'b1)
        cnt_t_2 = cnt_t_3 + $signed({3'b000, q_m_2[8], 1'b0}) + dc_bias_2;
    else
        cnt_t_2 = cnt_t_3 - $signed({3'b000, ~q_m_2[8], 1'b0}) - dc_bias_2;

//--------------------------------------------------------------------------------
// Pipeline stage 3, registered output
//--------------------------------------------------------------------------------
always @(posedge PixelClk) begin
    cnt_t_3     <= cnt_t_2;
    pDataOutRaw <= q_out_2; // encoded, ready to be serialized
end

endmodule
