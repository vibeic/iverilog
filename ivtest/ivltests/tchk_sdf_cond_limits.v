// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// A library flop declares placeholder limits (1.0) on "&&&"-qualified
// $setup/$hold and on $recovery; the SDF carries the characterized values as
// COND records and a negative RECOVERY. The COND records must bind to the
// qualified checks, the negative limit must annotate as 0, a check no SDF
// record supplied must not fire on its placeholder, and a real violation of
// an annotated limit must still fire.
`timescale 1ns/1ps
module ff(CLK, D, RN);
  input CLK, D, RN;
  reg notifier;
  integer fired;
  initial begin notifier = 0; fired = 0; end
  always @(notifier) if ($realtime > 0) fired = fired + 1; // not the initial X->0
  wire EN = RN;
  specify
    $setup(posedge D &&& (EN === 1'b1), posedge CLK &&& (EN === 1'b1), 1.0, notifier);
    $hold(posedge CLK &&& (EN === 1'b1), posedge D &&& (EN === 1'b1), 1.0, notifier);
    $recovery(posedge RN, posedge CLK, 1.0, notifier);
  endspecify
endmodule

module tb;
  reg CLK, RN;
  reg d_ok, d_viol, d_partial, d_bare, d_wrong;
  ff ok(CLK, d_ok, RN);
  ff viol(CLK, d_viol, RN);
  ff partial(CLK, d_partial, RN);
  ff bare(CLK, d_bare, RN);
  ff wrongcond(CLK, d_wrong, RN);
  initial begin
    CLK = 0; RN = 0;
    {d_ok, d_viol, d_partial, d_bare, d_wrong} = 0;
    $sdf_annotate("ivltests/tchk_sdf_cond_limits.sdf", tb, , , "MAXIMUM");
    #9.9 RN = 1;          // 0.1 before the edge at 10: placeholder recovery 1.0 would fire
    #0.1 CLK = 1;         // t=10
    #0.5 {d_ok, d_partial, d_bare, d_wrong} = 4'b1111; // hold interval 0.5: placeholder 1.0 would fire
    #4.5 CLK = 0;         // t=15
    #4.9 d_viol = 1;      // t=19.9, 0.1 before the edge: annotated setup 0.2 must fire
    #0.1 CLK = 1;         // t=20
    #5 CLK = 0;
    #5 $display("fired ok=%0d viol=%0d partial=%0d bare=%0d wrongcond=%0d",
                ok.fired, viol.fired, partial.fired, bare.fired, wrongcond.fired);
    if (ok.fired == 0 && viol.fired == 1 && partial.fired == 0 &&
        bare.fired == 0 && wrongcond.fired == 0)
      $display("PASSED");
    else
      $display("FAILED");
    $finish;
  end
endmodule
