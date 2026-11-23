// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ps
module tb;
  localparam FIRST = -2;
  reg clk = 0;
  reg [-2:0] d = 3'b011;
  wire en = 1;
  reg notifier;
  wire cdel;
  wire [6:4] dd;
  specify
    $setuphold(posedge clk, posedge d[FIRST], 5, 5, notifier, en, en, cdel, dd[4]);
    $setuphold(posedge clk, posedge d[0], 5, 5, notifier, en, en, cdel, dd[6]);
  endspecify
  initial begin
    // The two outer bits are crossed and the middle bit has no driver.
    #1;
    if (dd !== 3'b1z0) $fatal(1, "expected delayed 1z0, got %b", dd);
    d = 3'b100;
    #1;
    if (dd !== 3'b0z1) $fatal(1, "expected delayed 0z1, got %b", dd);
    $display("PASSED");
  end
endmodule
