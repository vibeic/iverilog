// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ps
module tb;
  typedef struct packed { logic [3:0] hi; logic [0:3] w; logic [3:0] lo; } p_t;
  reg clk = 0, nt;
  reg [1:0] d = 2'b10;
  wire en = 1, cdel;
  wire [0:3] standalone;
  wire p_t delayed;
  specify
    $setuphold(posedge clk, posedge d, 1, 1, nt, en, en, cdel, standalone[0 +: 2]);
    $setuphold(posedge clk, posedge d, 1, 1, nt, en, en, cdel, delayed.w[0 +: 2]);
  endspecify
  initial begin
    #1;
    $display("standalone=%b delayed=%b_%b_%b", standalone, delayed.hi, delayed.w, delayed.lo);
    if (standalone !== 4'b10zz || delayed !== {4'bzzzz, 4'b10zz, 4'bzzzz})
      $fatal(1, "delayed copy changed unselected bits");
    $display("PASSED");
  end
endmodule
