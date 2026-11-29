// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// A conditioned $setuphold or $recrem outside the executed shape keeps the
// skip: one warning, no check, and both delayed copies still driven. Each
// declaration is a shape that once made a design abort, fail to compile,
// or produce an unrunnable or unrecompilable simulation. Local bit-select
// terminals, local scalar condition expressions, specparam limits and one
// negative limit are executed; the negative SETUP delays the shared C
// stream by one tick, so the result is sampled after the delayed edge.
`timescale 1ns/1ns
module sub; wire en = 1; endmodule

module fb(input C, input [3:0] D, input E, S, K, input [1:0] W);
  wire \D[2] = 1'b0;          // spells the bit select below
  wire wn;                    // not a variable: cannot be a notifier
  reg n1 = 0, n2 = 0, n3 = 0, n4 = 0, n5 = 0, n6 = 0, n7 = 0, n8 = 0, n9 = 0,
      n10 = 0, n11 = 0, n12 = 0, n13 = 0, n14 = 0, n15 = 0, n16 = 0, n17 = 0,
      n18 = 0;
  wire c1, d1, c2, d2, c3, d3, c4, d4, c5, d5, c6, d6, c7, d7, c8, d8;
  wire c9, d9, c10, d10, c11, d11, c12, d12, c13, d13, c14, d14, c15, d15;
  wire c16, d16, c17, d17, c18, d18, c19, d19;
  wire [3:0] dv;
  specparam tlim = 10;
  sub s();
  specify
    // Bit-select terminal, also spelled by the escaped wire above.
    $setuphold(posedge C, D[2], 10, 10, n1, S, S, c1, d1);
    $recrem(posedge D[2], posedge C, 10, 10, n2, S, S, d2, c2);
    // Conditions that are not a bare local scalar.
    $setuphold(posedge C, E, 10, 10, n3, S && K, S && K, c3, d3);
    $setuphold(posedge C, E, 10, 10, n4, !S, , c4, d4);
    $setuphold(posedge C, E, 10, 10, n5, , S === 1'b1, c5, d5);
    $setuphold(posedge C, E, 10, 10, n6, S == 1'b1, S == 1'b1, c6, d6);
    $setuphold(posedge C, E, 10, 10, n7, 1'b1, 1'b1, c7, d7);
    $setuphold(posedge C, E, 10, 10, n8, W, W, c8, d8);
    $recrem(posedge E, posedge C, 10, 10, n9, ~S, ~S, d9, c9);
    // References outside the module.
    $setuphold(posedge C, E, 10, 10, n10, tb.en, tb.en, c10, d10);
    $recrem(posedge E, posedge C, 10, 10, n11, s.en, s.en, d11, c11);
    // Limits that are not nonnegative literals.
    $setuphold(posedge C, E, tlim, tlim, n12, S, S, c12, d12);
    $setuphold(posedge C, E, -1, 10, n13, S, S, c13, d13);
    // Limits that do not fit in 64-bit simulation ticks.
    $setuphold(posedge C, E, 1e30, 10, n17, S, S, c18, d18);
    $recrem(posedge E, posedge C, 10, 64'hFFFF_FFFF_FFFF_FFFF, n18, S, S, d19, c19);
    // Vector terminal, edge list, wire notifier.
    $setuphold(posedge C, D, 10, 10, n14, S, S, c14, dv);
    $setuphold(edge [01] C, E, 10, 10, n15, S, S, c15, d15);
    $setuphold(posedge C, E, 10, 10, wn, S, S, c16, d16);
    // Event qualifier outside the existing &&& set.
    $setuphold(posedge C &&& (S && K), E, 10, 10, n16, S, S, c17, d17);
  endspecify
endmodule

module tb;
  reg C = 0, E = 0, S = 1, K = 1;
  reg [3:0] D = 0;
  reg [1:0] W = 2'b11;
  wire en = 1;
  fb u(C, D, E, S, K, W);
  initial begin
    #100 D = 4'b1111; E = 1;
    #3 C = 1;
    #2;
    $display("ran ntf=%b", {u.n1, u.n2, u.n3, u.n4, u.n5, u.n6, u.n7, u.n8,
                            u.n9, u.n10, u.n11, u.n12, u.n13, u.n14, u.n15, u.n16,
                            u.n17, u.n18});
    $display("copies=%b", {u.c1, u.d1, u.c2, u.d2, u.c3, u.d3, u.c9, u.d9,
                           u.c10, u.d10, u.c11, u.d11, u.c14, u.dv, u.c17, u.d17,
                           u.c18, u.d18, u.c19, u.d19});
    $finish(0);
  end
endmodule
