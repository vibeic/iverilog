// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// A $setuphold notifier toggle must reach a UDP after that UDP has evaluated
// the reference edge, so its notifier row drives Q to X on a setup violation
// as well as on a hold violation (delayed and undelayed instances).
`timescale 1ns/1ns
primitive dffn(Q, D, CLK, N);
  output Q; input D, CLK, N; reg Q;
  table
    1 (01) ? : ? : 1;
    0 (01) ? : ? : 0;
    ? (?0) ? : ? : -;
    * b    ? : ? : -;
    ? ?    * : ? : x;
  endtable
endprimitive
module ffd(input CLK, D, output Q);
  reg ntf = 0; wire dC, dD;
  dffn u(Q, dD, dC, ntf);
  specify $setuphold(posedge CLK, D, 10, 10, ntf, , , dC, dD); endspecify
endmodule
module ffu(input CLK, D, output Q);
  reg ntf = 0;
  dffn u(Q, D, CLK, ntf);
  specify $setuphold(posedge CLK, D, 10, 10, ntf); endspecify
endmodule
module tb;
  reg C = 0, D = 0, failed = 0;
  wire Qd, Qu;
  ffd a(C, D, Qd); ffu b(C, D, Qu);
  initial begin
    #100 D = 1; #3 C = 1;          // setup violation at 103
    #20 if (Qd !== 1'bx || Qu !== 1'bx) begin
      $display("FAILED setup: Qd=%b Qu=%b", Qd, Qu); failed = 1;
    end
    C = 0; #50 D = 0; #50 C = 1; #3 D = 1;  // hold violation at 226
    #20 if (Qd !== 1'bx || Qu !== 1'bx) begin
      $display("FAILED hold: Qd=%b Qu=%b", Qd, Qu); failed = 1;
    end
    if (!failed) $display("PASSED");
    $finish(0);
  end
endmodule
