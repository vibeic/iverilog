// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ns
module m(input C, D, output dC, dD);
  reg ntf_sh, ntf_rr;
  initial begin ntf_sh = 0; ntf_rr = 0; end
  specify
    $setuphold(posedge C, D, 10, 10, ntf_sh, tb.en, , dC, dD);
    $recrem(posedge D, posedge C, 10, 10, ntf_rr, , tb.en, dD, dC);
  endspecify
endmodule

module tb;
  reg C = 0, D = 0;
  wire en = 1;
  wire dC, dD;
  m u(C, D, dC, dD);
  initial begin
    #1;
    if ({dC, dD} !== 2'b00) $fatal(1, "missing initial delayed copies");
    #99 D = 1;
    #1;
    if ({dC, dD} !== 2'b01) $fatal(1, "missing delayed data transition");
    #2 C = 1;
    #2;
    if ({dC, dD} !== 2'b11) $fatal(1, "missing delayed clock transition");
    if ({u.ntf_sh, u.ntf_rr} !== 2'b00) $fatal(1, "skipped check updated notifier");
    $display("PASSED");
    $finish(0);
  end
endmodule
