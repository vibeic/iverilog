// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Several standalone checks on one clock; a cbTchkViolation callback
// (vpi/tchk_bundle_reentry.c) drives the clock net with vpiNoDelay, so the
// checks receive the new value while the delivery that found the violation
// is still in progress. Each check must see the same sequence of values as
// with one fanout functor per check.
`timescale 1ns/1ns
module flop(input CLK, input EN);
  reg n = 0;
  specify
    $width(posedge CLK &&& EN, 5, 0, n);
    $period(posedge CLK, 20, n);
    $width(negedge CLK, 5, 0, n);
    $period(negedge CLK &&& EN, 20, n);
    $width(posedge CLK, 3, 0, n);
    $period(posedge CLK &&& EN, 9, n);
  endspecify
  always @(n) $display("%0t notifier %b", $time, n);
endmodule

module tb;
  reg clk = 0, en = 1;
  flop u(clk, en);
  initial begin
    $tchk_reentry(u.CLK);
    repeat (6) begin
      #2 clk = 1;
      #2 clk = 0;
    end
    #10 clk = 1;
    #10 clk = 0;
    #10 clk = 1;
    #10 $display("%0t done n=%b", $time, u.n);
    $finish(0);
  end
endmodule
