// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ps/1ps
module split_checks(input clk, d, output reg sn = 0, hn = 0);
   specify
      $setup(posedge d, posedge clk, 5, sn);
      $hold(posedge clk, posedge d, 5, hn);
   endspecify
endmodule

module tb;
   reg clk = 0, d = 0;
   wire sn, hn;
   split_checks u(clk, d, sn, hn);

   initial begin
      if ($test$plusargs("prior_setup"))
         $sdf_annotate("ivltests/setuphold_sdf_signed_prior_setup.sdf", tb);
      if ($test$plusargs("late_annotation"))
         #10;
      $sdf_annotate("ivltests/setuphold_sdf_signed_distinct_notifiers.sdf", tb);
      #(820 - $time) d = 1;   // 180 ps before CLK: violates 300 ps, but not the HDL 5 ps.
      #180 clk = 1;
      #1;
      $display("setup=%b hold=%b", sn, hn);
      if ({sn, hn} !== 2'b10)
         $fatal(1, "Lost the annotated setup violation");

      d = 0;
      #1 d = 1;   // 2 ps after CLK: no violation after hold is clamped to zero.
      #1;
      if (hn !== 1'b0)
         $fatal(1, "Negative hold was not clamped to zero");

      clk = 0;
      d = 0;
      #999 d = 1; // 1 ps before CLK: violates ordinary setup, not signed setup.
      #1 clk = 1;
      #1;
      if ({sn, hn} !== 2'b00)
         $fatal(1, "Distinct notifiers must not be paired into a signed window");
      $display("PASSED");
      $finish;
   end
endmodule
