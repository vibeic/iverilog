// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// vvp -tchk-notifier-off=<list>: in the listed instance only the $setup/$hold
// checks on the named data terminal (D) report without toggling the notifier.
// The same instance's $setup on SE, its $recovery and an unlisted instance's
// identical violation still toggle their notifiers.
`timescale 1ns/1ps
module ff(CLK, D, SE, RN);
  input CLK, D, SE, RN;
  reg nd, nse, nrn;
  integer fired_d, fired_se, fired_rn;
  initial begin nd = 0; nse = 0; nrn = 0; fired_d = 0; fired_se = 0; fired_rn = 0; end
  always @(nd) if ($realtime > 0) fired_d = fired_d + 1;
  always @(nse) if ($realtime > 0) fired_se = fired_se + 1;
  always @(nrn) if ($realtime > 0) fired_rn = fired_rn + 1;
  specify
    $setup(posedge D, posedge CLK, 1.0, nd);
    $setup(posedge SE, posedge CLK, 1.0, nse);
    $recovery(posedge RN, posedge CLK, 1.0, nrn);
  endspecify
endmodule

module tb;
  reg CLK, D, SE, RN;
  ff listed(CLK, D, SE, RN);
  ff unlisted(CLK, D, SE, RN);
  initial begin
    CLK = 0; D = 0; SE = 0; RN = 0;
    #9.5 begin D = 1; SE = 1; RN = 1; end  // 0.5 before the edge: all three 1.0 checks violate
    #0.5 CLK = 1;
    #5 $display("listed d=%0d se=%0d rn=%0d unlisted d=%0d se=%0d rn=%0d",
                listed.fired_d, listed.fired_se, listed.fired_rn,
                unlisted.fired_d, unlisted.fired_se, unlisted.fired_rn);
    if (listed.fired_d == 0 && listed.fired_se == 1 && listed.fired_rn == 1 &&
        unlisted.fired_d == 1 && unlisted.fired_se == 1 && unlisted.fired_rn == 1)
      $display("PASSED");
    else
      $display("FAILED");
    $finish;
  end
endmodule
