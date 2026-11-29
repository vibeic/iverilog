// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// An SDF terminal written as the indexed port D[2] must not annotate a check
// on the escaped scalar \D[2] ; the escaped spelling D\[2\] must. The
// conditioned check on the bit select is executed, and only the indexed
// spelling D[2] can annotate it.
`timescale 1ns/1ns
module leaf(input C, input [3:0] D, input S, E);
  wire \D[2] = E;
  reg selected = 0, escaped = 0, escaped_c = 0, other = 0;
  specify
    $setuphold(posedge C, D[2], 2, 2, selected, S, S);
    $setuphold(posedge C, \D[2] , 2, 2, escaped);
    $setuphold(posedge C, \D[2] , 2, 2, escaped_c, S, S);
    $setuphold(posedge C, E, 2, 2, other);
  endspecify
endmodule
module tb;
  reg C=0, S=1, E=0; reg [3:0] D=0;
  reg [8*64-1:0] sdf;
  leaf u(C,D,S,E);
  initial begin
    if ($value$plusargs("sdf=%s", sdf)) $sdf_annotate(sdf, u);
    #100 E=1;
    #3 C=1;
    #2 $display("selected=%b escaped=%b escaped_c=%b other=%b",
                u.selected, u.escaped, u.escaped_c, u.other);
    $finish(0);
  end
endmodule
