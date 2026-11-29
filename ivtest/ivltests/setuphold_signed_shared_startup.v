// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// A negative HDL SETUP shifts the shared delayed reference stream. A second
// check on the same terminals must not compare the raw time-zero values with
// the replayed delayed ones: only the real setup violation is reported.
`timescale 1ns/1ns
module leaf(input C, input E, S);
  reg n_pos = 0, n_neg = 0;
  wire c_pos, d_pos, c_neg, d_neg;
  specify
    $setuphold(posedge C, E, 10, 10, n_pos, S, S, c_pos, d_pos);
    $setuphold(posedge C, E, -1, 10, n_neg, S, S, c_neg, d_neg);
  endspecify
endmodule
module tb;
  reg C = 0, E = 0, S = 1;
  leaf u(C, E, S);
  initial begin
    #100 E = 1;
    #3 C = 1;
    #20 $display("n_pos=%b n_neg=%b c_pos=%b d_pos=%b", u.n_pos, u.n_neg, u.c_pos, u.d_pos);
    if (u.n_pos === 1'b1 && u.n_neg === 1'b0) $display("PASSED");
    else $display("FAILED");
    $finish(0);
  end
endmodule
