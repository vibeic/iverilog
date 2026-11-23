// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
module test;
  typedef struct packed { logic [1:0] a; logic [1:0] b; } inner_t;
  typedef struct packed { logic hi; inner_t s; logic lo; } outer_t;
  wire outer_t p;
  outer_t q;
  assign p.s[0] = 1'b1;
  initial begin
    #1;
    // The member is a flat [3:0] slice. Its bit zero is not p's bit zero.
    if (p !== 6'bzzzz1z) $fatal(1, "p = %b", p);
    q = 6'b100001;
    q.s[2:1] = 2'b10;
    if (q !== 6'b101001) $fatal(1, "q = %b", q);
    if (q.s[2:1] !== 2'b10) $fatal(1, "q.s[2:1] = %b", q.s[2:1]);
    $display("PASSED");
  end
endmodule
