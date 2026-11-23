// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// Crossed delayed bits: each destination bit follows its own source bit, and
// a destination bit that no declaration names stays undriven.
`timescale 1ns/1ps
module tb;
  reg clk = 0;
  reg [1:0] d = 2'b01;
  reg [-2:0] n = 3'b011;
  wire en = 1;
  reg notifier;
  wire cdel;
  wire [1:0] dd;
  wire [6:4] nd;
  specify
    $setuphold(posedge clk, posedge d[0], 5, 5, notifier, en, en, cdel, dd[1]);
    $setuphold(posedge clk, posedge d[1], 5, 5, notifier, en, en, cdel, dd[0]);
    $setuphold(posedge clk, posedge n[-2], 5, 5, notifier, en, en, cdel, nd[4]);
    $setuphold(posedge clk, posedge n[0], 5, 5, notifier, en, en, cdel, nd[6]);
  endspecify
  initial begin
    #1;
    if (dd !== 2'b10 || nd !== 3'b1z0) begin
      $display("FAILED initial: dd=%b nd=%b", dd, nd);
      $finish(0);
    end
    d = 2'b10; n = 3'b100;
    #1;
    if (dd !== 2'b01 || nd !== 3'b0z1) begin
      $display("FAILED update: dd=%b nd=%b", dd, nd);
      $finish(0);
    end
    $display("PASSED");
  end
endmodule
