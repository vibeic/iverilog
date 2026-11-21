// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Without $sdf_annotate the declared limits stay in force: the same 0.5 hold
// interval violates the declared 1.0 qualified $hold.
`timescale 1ns/1ps
module ff(CLK, D, RN);
  input CLK, D, RN;
  reg notifier;
  integer fired;
  initial begin notifier = 0; fired = 0; end
  always @(notifier) if ($realtime > 0) fired = fired + 1; // not the initial X->0
  wire EN = RN;
  specify
    $hold(posedge CLK &&& (EN === 1'b1), posedge D &&& (EN === 1'b1), 1.0, notifier);
  endspecify
endmodule

module tb;
  reg CLK, RN, D;
  ff c(CLK, D, RN);
  initial begin
    CLK = 0; RN = 1; D = 0;
    #10 CLK = 1;
    #0.5 D = 1;
    #5 if (c.fired == 1) $display("PASSED"); else $display("FAILED fired=%0d", c.fired);
    $finish;
  end
endmodule
