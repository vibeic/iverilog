// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// vvp -tchk-notifier-off=<list>: the listed instance's check still reports
// its violation but leaves the notifier unchanged; an unlisted instance with
// the same violation toggles its notifier as usual.
`timescale 1ns/1ps
module ff(CLK, D);
  input CLK, D;
  reg notifier;
  integer fired;
  initial begin notifier = 0; fired = 0; end
  always @(notifier) if ($realtime > 0) fired = fired + 1;
  specify
    $setup(posedge D, posedge CLK, 1.0, notifier);
  endspecify
endmodule

module tb;
  reg CLK, D;
  ff listed(CLK, D);
  ff unlisted(CLK, D);
  initial begin
    CLK = 0; D = 0;
    #9.5 D = 1;          // 0.5 before the edge: violates the 1.0 setup in both
    #0.5 CLK = 1;
    #5 $display("fired listed=%0d unlisted=%0d", listed.fired, unlisted.fired);
    if (listed.fired == 0 && unlisted.fired == 1) $display("PASSED");
    else $display("FAILED");
    $finish;
  end
endmodule
