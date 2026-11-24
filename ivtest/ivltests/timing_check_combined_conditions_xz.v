// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The timestamp (T) and timecheck (K) conditions of $setuphold and $recrem
// over all four values at both events, for all four halves: 4 x 256 cases.
// Only T = 1 at the event that opens the window together with K = 1 at the
// event that closes it is a violation. 0, X and Z disable, and a condition
// value at the other event is ignored. Cases are 100 ns apart, far outside
// the 10 ns limits, so a stamp from an earlier case never violates.
`timescale 1ns/1ns
module sh(input C, D, T, K);
  reg ntf = 0;
  specify $setuphold(posedge C, posedge D, 10, 10, ntf, T, K); endspecify
endmodule

module rr(input R, C, T, K);
  reg ntf = 0;
  specify $recrem(posedge R, posedge C, 10, 10, ntf, T, K); endspecify
endmodule

module tb;
  // Per half: a is the reference, b the data. Setup and removal open the
  // window on data; hold and recovery on reference.
  reg sa = 0, sb = 0, ha = 0, hb = 0, ra = 0, rb = 0, ma = 0, mb = 0;
  reg T = 0, K = 0;
  sh setup  (sa, sb, T, K);
  sh hold   (ha, hb, T, K);
  rr recov  (ra, rb, T, K);
  rr removal(ma, mb, T, K);

  integer errors = 0, violations = 0, code;
  reg [3:0] was_ntf, now_ntf, want;

  function value(input [1:0] v);
    case (v)
      2'd0: value = 1'b0;
      2'd1: value = 1'b1;
      2'd2: value = 1'bx;
      default: value = 1'bz;
    endcase
  endfunction

  initial begin
    for (code = 0; code < 256; code = code + 1) begin
      #94;
      was_ntf = {setup.ntf, hold.ntf, recov.ntf, removal.ntf};
      T = value(code[7:6]); K = value(code[5:4]);
      #1 sb = 1; ha = 1; ra = 1; mb = 1;            // first events
      #2 T = value(code[3:2]); K = value(code[1:0]);
      #1 sa = 1; hb = 1; rb = 1; ma = 1;            // second events
      #1;
      now_ntf = {setup.ntf, hold.ntf, recov.ntf, removal.ntf};
      want = (code[7:6] == 2'd1 && code[1:0] == 2'd1) ? 4'b1111 : 4'b0000;
      if ((now_ntf ^ was_ntf) !== want) begin
        $display("FAILED T1=%0d K1=%0d T2=%0d K2=%0d toggled=%b",
                 code[7:6], code[5:4], code[3:2], code[1:0], now_ntf ^ was_ntf);
        errors = errors + 1;
      end
      if ((now_ntf ^ was_ntf) === 4'b1111) violations = violations + 4;
      #1 sa = 0; sb = 0; ha = 0; hb = 0; ra = 0; rb = 0; ma = 0; mb = 0;
      T = 0; K = 0;
    end
    if (errors == 0 && violations == 64) $display("PASSED");
    else $display("FAILED errors=%0d violations=%0d", errors, violations);
    $finish(0);
  end
endmodule
