// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// Delayed terminals that cannot be a copy of exactly the selected bits are
// compile errors, whether or not specify timing is enabled.
module child;
  wire c;
endmodule
module tb;
  reg clk, nt;
  reg [3:0] d;
  integer i;
  wire en = 1;
  wire cdel;
  wire [3:0] dd;
  wire [1:0] w2;
  reg  [1:0] rdel;
  wire [1:0] arr [0:1];
  reg  [1:0] rarr [0:1];
  child u();
  typedef struct packed { logic [3:0] hi; logic [0:3] w; logic [3:0] lo; } p_t;
  typedef struct packed { logic [3:0] hi; logic [3:0] w; logic [3:0] lo; } q_t;
  wire p_t asc;
  wire q_t desc;

  specify
    $setuphold(posedge clk, posedge d[i], 1, 1, nt, en, en, cdel, dd[0]);
    $setuphold(posedge clk, posedge d[0], 1, 1, nt, en, en, cdel, dd[i]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, dd);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, rdel);
    $setuphold(posedge clk, posedge d[5], 1, 1, nt, en, en, cdel, w2[0]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, dd[4:3]);
    $setuphold(posedge clk, posedge d[2], 1, 1, nt, en, en, cdel, w2[1]);
    $setuphold(posedge clk, posedge d[3], 1, 1, nt, en, en, cdel, w2[1]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, arr);
    $setuphold(posedge clk, posedge rarr[0], 1, 1, nt, en, en, cdel, w2);
    $setuphold(posedge clk, posedge dd[1:0], 1, 1, nt, en, en, cdel, dd[2:1]);
    $setuphold(posedge clk, posedge d[0], 1, 1, nt, en, en, cdel, u.c);
    $recrem(posedge clk, posedge d[0], 1, 1, nt, en, en, cdel, w2[0 +: 2]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, asc.w[-1 +: 2]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, asc.w[3 +: 2]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, desc.w[4:3]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, desc.w[0 -: 2]);
    $recrem(posedge clk, posedge asc.w[3 +: 2], 1, 1, nt, en, en, cdel, w2);
  endspecify
endmodule
