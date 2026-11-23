// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// A delayed terminal may be a word, or bits of a word, of a local net array.
`timescale 1ns/1ps
module tb;
  reg clk = 0;
  reg [3:0] d = 4'b0110;
  wire [1:0] src [1:2];
  wire en = 1;
  reg nt;
  wire cdel;
  wire [1:0] wa [0:2];
  wire [1:0] fw;
  assign src[1] = d[3:2];
  assign src[2] = d[1:0];
  specify
    $setuphold(posedge clk, posedge d[3], 1, 1, nt, en, en, cdel, wa[1][0]);
    $setuphold(posedge clk, posedge d[1:0], 1, 1, nt, en, en, cdel, wa[2]);
    $setuphold(posedge clk, posedge src[1], 1, 1, nt, en, en, cdel, fw);
  endspecify
  integer errors = 0;
  task check_all;
    begin
      if (wa[0] !== 2'bzz || wa[1] !== {1'bz, d[3]} || wa[2] !== d[1:0]
          || fw !== d[3:2]) begin
        $display("FAILED wa=%b_%b_%b fw=%b d=%b", wa[0], wa[1], wa[2], fw, d);
        errors = errors + 1;
      end
    end
  endtask
  initial begin
    #1 check_all;
    d = ~d;
    #1 check_all;
    if (errors == 0) $display("PASSED");
  end
endmodule
