// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// Selects of ascending members reached through packed and unpacked arrays
// of structs, and of an enum member with an ascending range. Each expected
// value is written out from the declared ranges, not read back.
module test;
  typedef enum logic [0:3] { E0 = 4'b0000, EA = 4'b1100, EB = 4'b0011 } e_t;
  typedef struct packed { logic [3:0] hi; logic [0:3] w; e_t e; logic [3:0] lo; } p_t;
  p_t [1:0] pk;          // packed array of structs
  p_t       up [0:1];    // unpacked array of structs
  wire [1:0] c_pk = pk[1].w[0 +: 2];
  wire [1:0] c_up = up[1].w[2 -: 2];
  integer errors = 0;
  task check(input [15:0] got, input [15:0] exp, input [8*24-1:0] what);
    if (got !== exp) begin
      $display("FAILED %0s: got %b, expected %b", what, got, exp);
      errors = errors + 1;
    end
  endtask
  initial begin
    // pk[1] = {hi, w, e, lo}: w = 1000 (w[0] is its leftmost bit), e = EA.
    pk[1] = {4'b0000, 4'b1000, EA, 4'b0000};
    pk[0] = 16'hffff;
    up[1] = {4'b1111, 4'b0001, EB, 4'b1111};
    up[0] = 16'h0000;
    #1;
    check(pk[1].w[0 +: 2], 2'b10, "pk[1].w[0 +: 2]");
    check(c_pk,            2'b10, "assign pk[1].w[0 +: 2]");
    check(pk[1].w[1 +: 3], 3'b000, "pk[1].w[1 +: 3]");
    check(pk[1].w[0],      1'b1,  "pk[1].w[0]");
    check(pk[1].e[0 +: 2], 2'b11, "pk[1].e[0 +: 2]");
    check(pk[1].e[2 -: 2], 2'b10, "pk[1].e[2 -: 2]");
    check(up[1].w[2 -: 2], 2'b00, "up[1].w[2 -: 2]");
    check(c_up,            2'b00, "assign up[1].w[2 -: 2]");
    check(up[1].w[3 -: 2], 2'b01, "up[1].w[3 -: 2]");
    check(up[1].e[2:3],    2'b11, "up[1].e[2:3]");
    // Writes through the arrays touch only the selected bits.
    pk[1].w[1] = 1'b1;
    up[1].w[0:1] = 2'b11;
    #1;
    check(pk[1], {4'b0000, 4'b1100, 4'b1100, 4'b0000}, "pk[1] after write");
    check(pk[0], 16'hffff, "pk[0] untouched");
    check(up[1], {4'b1111, 4'b1101, 4'b0011, 4'b1111}, "up[1] after write");
    if (errors == 0) $display("PASSED");
  end
endmodule
