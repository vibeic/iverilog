// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
module test;
  typedef struct packed { logic hi; logic [0:3] w; logic lo; } outer_t;
  wire outer_t p;
  reg [2:0] rhs;
  // These clipped drivers are disjoint; neither can drive hi or lo.
  assign p.w[-1 +: 3] = 3'b110;
  assign p.w[4 -: 3] = rhs;
  initial begin
    rhs = 3'b011;
    #1;
    if (p !== 6'bz1001z) $fatal(1, "p = %b", p);
    rhs = 3'b100;
    #1;
    if (p !== 6'bz1010z) $fatal(1, "p = %b after changing rhs", p);
    $display("PASSED");
  end
endmodule
