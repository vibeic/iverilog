// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ps/1ps
module setup_only(input clk, d, output reg notifier = 0);
   specify
      $setup(posedge d, posedge clk, 5, notifier);
   endspecify
endmodule

module tb;
   reg clk = 0, d = 0;
   wire notifier;
   setup_only u(clk, d, notifier);

   initial begin
      $sdf_annotate("ivltests/setuphold_sdf_signed_setup_only.sdf", tb);
      #820 d = 1;   // 180 ps before CLK: violates 300 ps, but not the HDL 5 ps.
      #180 clk = 1;
      #1;
      $display("notifier=%b", notifier);
      if (notifier !== 1'b1)
         $fatal(1, "Lost the annotated standalone setup violation");
      $display("PASSED");
      $finish;
   end
endmodule
