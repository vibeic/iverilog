// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// SDF annotates conditioned $setuphold and $recrem like unconditioned ones:
// the model's placeholder limits (1) are replaced by 10, so a 3 ns interval
// violates only where the timestamp/timecheck condition is 1.
`timescale 1ns/1ns
module csh(input C, D, S, output dC, dD);
  reg ntf; initial ntf = 0;
  specify $setuphold(posedge C, posedge D, 1, 1, ntf, S, S, dC, dD); endspecify
endmodule

module crr(input R, C, S, output dR, dC);
  reg ntf; initial ntf = 0;
  specify $recrem(posedge R, posedge C, 1, 1, ntf, S, S, dR, dC); endspecify
endmodule

module tb;
  reg C = 0, D = 0, R = 0, on = 1, off = 0;
  wire a0, a1, a2, a3, b0, b1, b2, b3;
  csh sh_on (C, D, on,  a0, a1);
  csh sh_off(C, D, off, a2, a3);
  crr rr_on (R, C, on,  b0, b1);
  crr rr_off(R, C, off, b2, b3);
  initial begin
    if ($test$plusargs("annotate"))
      $sdf_annotate("ivltests/timing_check_combined_conditions_sdf.sdf", tb);
    #100 D = 1; R = 1;
    #3 C = 1;
    #1 $display("annotated=%0d sh_on=%b sh_off=%b rr_on=%b rr_off=%b",
                $test$plusargs("annotate") != 0, sh_on.ntf, sh_off.ntf,
                rr_on.ntf, rr_off.ntf);
    if ({sh_on.ntf, sh_off.ntf, rr_on.ntf, rr_off.ntf}
        !== ($test$plusargs("annotate") ? 4'b1010 : 4'b0000))
      $display("FAILED");
    else
      $display("PASSED");
    $finish(0);
  end
endmodule
