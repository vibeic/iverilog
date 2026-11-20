// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// A SETUP/HOLD record for a cell that executes no $setup/$hold check (its
// model may use $setuphold, which vvp does not run) annotates nothing and is
// not an annotation error; a cell that has such checks but none on the named
// terminals still reports "Unable to match".
`timescale 1ns/1ps
module plain(CLK, D);
  input CLK, D;
endmodule
module checked(CLK, D, E);
  input CLK, D, E;
  reg n;
  specify
    $setup(posedge E, posedge CLK, 1.0, n);
  endspecify
endmodule
module tb;
  reg CLK = 0, D = 0, E = 0;
  plain p(CLK, D);
  checked c(CLK, D, E);
  initial begin
    $sdf_annotate("ivltests/tchk_sdf_no_check.sdf", tb);
    #1 $display("PASSED");
    $finish;
  end
endmodule
