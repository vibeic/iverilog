// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
module test;
  typedef struct packed { logic [3:0] w; logic [3:0] lo; } edge_t;
  typedef struct packed { logic hi; logic [0:3] w; logic lo; } inner_t;
  edge_t p;
  inner_t q;
  reg extra;
  inner_t a [0:1];
  integer idx = 0;
  function integer next_idx();
    idx = idx + 1;
    next_idx = idx;
  endfunction
  initial begin
    // A write straddling the outermost MSB worked before the original fix.
    p = 8'h05;
    p.w[4:2] = 3'b011;
    if (p !== 8'hc5) $fatal(1, "p = %h", p);

    // Straddle both ends of an ascending member. Neither neighbor is
    // written. The two discarded LSBs must still consume RHS bits, even
    // when the select is part of a larger concatenation.
    q = 6'b100001;
    {q.w[-1:5], extra} = 8'b00110101;
    if ({q, extra} !== 7'b1011011) $fatal(1, "q = %b, extra = %b", q, extra);

    // Nonblocking write with LSB padding. The low neighbor must stay 1.
    q.w[2:4] <= 3'b010;
    #1;
    if (q !== 6'b101011) $fatal(1, "q after NBA = %b", q);

    // Padding must not re-evaluate the array word index.
    a[0] = 6'b111111;
    a[1] = 6'b100001;
    a[next_idx()].w[-1:5] = 7'b0011010;
    if (idx !== 1 || a[0] !== 6'b111111 || a[1] !== 6'b101101)
      $fatal(1, "idx = %d, a[0] = %b, a[1] = %b", idx, a[0], a[1]);
    $display("PASSED");
  end
endmodule
