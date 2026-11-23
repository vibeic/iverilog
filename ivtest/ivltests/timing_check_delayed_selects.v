// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// Delayed terminals that are constant selects copy exactly the selected bits:
// descending, ascending and negative ranges, part and indexed part-selects,
// and packed struct members, on either side.
`timescale 1ns/1ps
module tb;
  reg clk = 0;
  reg [7:0] d = 8'b1010_0110;       // descending
  reg [0:3] a = 4'b1100;            // ascending
  reg [-1:-4] n = 4'b0011;          // negative descending
  typedef struct packed { logic [3:0] hi; logic [0:3] w; logic [3:0] lo; } p_t;
  p_t s;
  wire en = 1;
  reg nt;
  wire cdel;
  wire [3:0] dp;        // part-select from d[5:2]
  wire [0:3] up;        // indexed up from d[1 +: 4] into ascending
  wire [3:0] dn;        // indexed down
  wire [1:0] ar;        // from ascending a[1:2]
  wire [5:2] ng;        // negative range source n[-2:-3] into dest [4:3]
  wire [3:0] sm;        // struct member s.w
  wire [1:0] sb;        // struct member bits s.hi[2:1]
  wire [7:0] sd;        // part-select of destination
  wire p_t ws;          // struct members of a destination net
  initial s = 12'b1001_0110_0011;
  specify
    $setuphold(posedge clk, posedge d[5:2], 1, 1, nt, en, en, cdel, dp);
    $setuphold(posedge clk, posedge d[1 +: 4], 1, 1, nt, en, en, cdel, up);
    $setuphold(posedge clk, posedge d[7 -: 4], 1, 1, nt, en, en, cdel, dn);
    $setuphold(posedge clk, posedge a[1:2], 1, 1, nt, en, en, cdel, ar);
    $setuphold(posedge clk, posedge n[-2:-3], 1, 1, nt, en, en, cdel, ng[4:3]);
    $setuphold(posedge clk, posedge s.w, 1, 1, nt, en, en, cdel, sm);
    $setuphold(posedge clk, posedge s.hi[2:1], 1, 1, nt, en, en, cdel, sb);
    $setuphold(posedge clk, posedge d[3:0], 1, 1, nt, en, en, cdel, sd[7:4]);
    $setuphold(posedge clk, posedge a[3], 1, 1, nt, en, en, cdel, sd[0]);
    $setuphold(posedge clk, posedge d[6:3], 1, 1, nt, en, en, cdel, ws.w);
    $setuphold(posedge clk, posedge s.w[1], 1, 1, nt, en, en, cdel, ws.lo[2]);
  endspecify
  integer errors = 0;
  task chk(input [63:0] got, input [63:0] exp, input [8*16-1:0] what);
    if (got !== exp) begin $display("FAILED %0s got %b exp %b", what, got, exp); errors = errors + 1; end
  endtask
  task check_all;
    begin
      chk(dp, d[5:2], "part");
      chk(up, d[4:1], "idx up");
      chk(dn, d[7:4], "idx down");
      chk(ar, {a[1], a[2]}, "ascending");
      chk(ng, {1'bz, n[-2], n[-3], 1'bz}, "negative");
      chk(sm, s.w, "member");
      chk(sb, s.hi[2:1], "member bits");
      chk(sd, {d[3:0], 3'bzzz, a[3]}, "dest part");
      chk(ws, {4'bzzzz, d[6:3], 1'bz, s.w[1], 2'bzz}, "dest member");
    end
  endtask
  initial begin
    #1 check_all;
    d = ~d; a = ~a; n = ~n; s = ~s;
    #1 check_all;
    if (errors == 0) $display("PASSED");
  end
endmodule
