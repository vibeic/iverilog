// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// Member selects that cannot be honoured exactly are compile errors rather
// than accesses to neighbouring members.
module test;
  typedef struct packed { logic [3:0] hi; logic [0:3] w; logic [3:0] lo; } p_t;
  p_t p;
  wire p_t n;
  logic [1:0] r;
  assign n.w[1:0] = 2'b11;       // written against w's direction
  assign n.w[4] = 1'b1;          // outside w
  initial begin
    r = p.w[2:1];                 // written against w's direction
    p.w[1:0] = 2'b11;            // written against w's direction
    p.w[0 +: 2] = 2'b11;         // unsupported procedural indexed write
  end
endmodule
