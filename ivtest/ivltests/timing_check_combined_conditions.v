// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// $setuphold and $recrem with timestamp (S) and timecheck (T) conditions on
// local scalar nets, as standard-cell models write them. The timestamp
// condition gates the event that starts a window (setup: data, hold:
// reference, recovery: reference, removal: data); the timecheck condition
// gates the event that compares. Both are sampled at their own event.
`timescale 1ns/1ns
module sh(input C, D, S, T, output dC, dD);
  reg ntf; initial ntf = 0;
  specify $setuphold(posedge C, D, 10, 10, ntf, S, T, dC, dD); endspecify
endmodule

module sh_ts(input C, D, S, output dC, dD);
  reg ntf; initial ntf = 0;
  specify $setuphold(posedge C, D, 10, 10, ntf, S, , dC, dD); endspecify
endmodule

module sh_tc(input C, D, T);
  reg ntf; initial ntf = 0;
  specify $setuphold(posedge C, D, 10, 10, ntf, , T); endspecify
endmodule

module rr(input R, C, S, T, output dR, dC);
  reg ntf; initial ntf = 0;
  specify $recrem(posedge R, posedge C, 10, 10, ntf, S, T, dR, dC); endspecify
endmodule

// An escaped identifier that spells a bit select is an ordinary scalar.
module esc(input C, E, S);
  wire \D[2] = E;
  reg ntf; initial ntf = 0;
  specify $setuphold(posedge C, \D[2] , 10, 10, ntf, S, S); endspecify
endmodule

module tb;
  // Setup side: data at 100, clock at 103.
  reg sC = 0, sD = 0;
  reg s_on_S = 1, s_on_T = 1, s_ts0_S = 0, s_ts0_T = 1, s_tc0_S = 1, s_tc0_T = 0;
  reg s_late_S = 1, s_late_T = 1;
  wire w0, w1, w2, w3, w4, w5, w6, w7;
  sh s_on  (sC, sD, s_on_S,  s_on_T,  w0, w1);
  sh s_ts0 (sC, sD, s_ts0_S, s_ts0_T, w2, w3);
  sh s_tc0 (sC, sD, s_tc0_S, s_tc0_T, w4, w5);
  sh s_late(sC, sD, s_late_S, s_late_T, w6, w7);

  // Hold side: clock at 100, data at 103.
  reg hC = 0, hD = 0;
  reg h_on_S = 1, h_on_T = 1, h_ts0_S = 0, h_ts0_T = 1, h_tc0_S = 1, h_tc0_T = 0;
  wire x0, x1, x2, x3, x4, x5;
  sh h_on (hC, hD, h_on_S,  h_on_T,  x0, x1);
  sh h_ts0(hC, hD, h_ts0_S, h_ts0_T, x2, x3);
  sh h_tc0(hC, hD, h_tc0_S, h_tc0_T, x4, x5);

  // One condition only.
  reg o_S0 = 0, o_S1 = 1, o_T0 = 0;
  wire y0, y1, y2, y3;
  sh_ts ts_only_off(sC, sD, o_S0, y0, y1);
  sh_ts ts_only_on (sC, sD, o_S1, y2, y3);
  sh_tc tc_only_off(sC, sD, o_T0);

  // Recovery side: control at 100, clock at 103.
  reg rR = 0, rC = 0;
  reg r_on_S = 1, r_on_T = 1, r_ts0_S = 0, r_ts0_T = 1, r_tc0_S = 1, r_tc0_T = 0;
  wire z0, z1, z2, z3, z4, z5;
  rr r_on (rR, rC, r_on_S,  r_on_T,  z0, z1);
  rr r_ts0(rR, rC, r_ts0_S, r_ts0_T, z2, z3);
  rr r_tc0(rR, rC, r_tc0_S, r_tc0_T, z4, z5);

  // Removal side: clock at 100, control at 103.
  reg mR = 0, mC = 0;
  reg m_on_S = 1, m_on_T = 1, m_ts0_S = 0, m_ts0_T = 1, m_tc0_S = 1, m_tc0_T = 0;
  wire v0, v1, v2, v3, v4, v5;
  rr m_on (mR, mC, m_on_S,  m_on_T,  v0, v1);
  rr m_ts0(mR, mC, m_ts0_S, m_ts0_T, v2, v3);
  rr m_tc0(mR, mC, m_tc0_S, m_tc0_T, v4, v5);

  reg eC = 0, eE = 0, eS = 1;
  esc e(eC, eE, eS);

  reg failed = 0;
  task expect(input [8*12-1:0] name, input got, input want);
    if (got !== want) begin
      $display("FAILED %0s: notifier %b, expected %b", name, got, want);
      failed = 1;
    end
  endtask

  initial begin
    #100 sD = 1; hC = 1; rR = 1; mC = 1; eE = 1;
    #1 s_late_S = 0;          // after the data stamp: setup still checked
    #2 sC = 1; hD = 1; rC = 1; mR = 1; eC = 1;
    #1;
    expect("s_on",  s_on.ntf,  1);
    expect("s_ts0", s_ts0.ntf, 0);
    expect("s_tc0", s_tc0.ntf, 0);
    expect("s_late", s_late.ntf, 1);
    expect("h_on",  h_on.ntf,  1);
    expect("h_ts0", h_ts0.ntf, 0);
    expect("h_tc0", h_tc0.ntf, 0);
    expect("ts_off", ts_only_off.ntf, 0);
    expect("ts_on",  ts_only_on.ntf,  1);
    expect("tc_off", tc_only_off.ntf, 0);
    expect("r_on",  r_on.ntf,  1);
    expect("r_ts0", r_ts0.ntf, 0);
    expect("r_tc0", r_tc0.ntf, 0);
    expect("m_on",  m_on.ntf,  1);
    expect("m_ts0", m_ts0.ntf, 0);
    expect("m_tc0", m_tc0.ntf, 0);
    expect("esc",   e.ntf,     1);
    // The delayed copies are driven whatever the conditions.
    if ({w0, w1, w2, w3, x0, x1, z0, z1, v0, v1} !== 10'b11_11_11_11_11) begin
      $display("FAILED delayed copies");
      failed = 1;
    end
    if (!failed) $display("PASSED");
    $finish(0);
  end
endmodule
