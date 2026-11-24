// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ns
module leaf(input C, input [3:0] D, input S,
            output dC_sh, dD_sh, dD_rr, dC_rr);
  wire \D[2] = 1'b0;
  reg ntf_sh, ntf_rr, ntf_control;
  initial begin ntf_sh = 0; ntf_rr = 0; ntf_control = 0; end
  specify
    $setuphold(posedge C, D[2], 10, 10, ntf_sh, S, S, dC_sh, dD_sh);
    $recrem(posedge D[2], posedge C, 10, 10, ntf_rr, S, S, dD_rr, dC_rr);
    $setuphold(posedge C, D[1], 10, 10, ntf_control, S, S);
  endspecify
endmodule

module tb;
  reg C = 0, S = 1;
  reg [3:0] D = 0;
  wire dC_sh, dD_sh, dD_rr, dC_rr;
  leaf u(C, D, S, dC_sh, dD_sh, dD_rr, dC_rr);
  initial begin
    #1;
    if ({dC_sh, dD_sh, dD_rr, dC_rr} !== 4'b0000)
      $fatal(1, "missing initial delayed copies");
    #99 D[2:1] = 2'b11;
    #1;
    if ({dC_sh, dD_sh, dD_rr, dC_rr} !== 4'b0110)
      $fatal(1, "delayed copies must follow the selected bit");
    if (u.\D[2] !== 1'b0)
      $fatal(1, "escaped identifier was modified");
    #2 C = 1;
    #2;
    if ({dC_sh, dD_sh, dD_rr, dC_rr} !== 4'b1111)
      $fatal(1, "missing delayed clock transition");
    if ({u.ntf_sh, u.ntf_rr, u.ntf_control} !== 3'b001)
      $fatal(1, "only the noncolliding check should update its notifier");
    $display("PASSED");
    $finish(0);
  end
endmodule
