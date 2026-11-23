// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ps/1ps
module signed_split(input clk, d, en, output reg violation = 0);
   specify
      $setup(posedge d &&& (en === 1'b1), posedge clk &&& (en === 1'b1), 5, violation);
      $hold(posedge clk &&& (en === 1'b1), posedge d &&& (en === 1'b1), 5, violation);
   endspecify
endmodule

module tb;
   reg clk = 0;
   reg [6:0] data = 0;
   wire [6:0] violations;
   signed_split u_near(clk, data[0], 1'b1, violations[0]);
   signed_split u_inside(clk, data[1], 1'b1, violations[1]);
   signed_split u_far(clk, data[2], 1'b1, violations[2]);
   signed_split u_two(clk, data[3], 1'b1, violations[3]);
   signed_split u_disabled(clk, data[4], 1'b0, violations[4]);
   signed_split u_edge(clk, data[5], 1'b1, violations[5]);
   signed_split u_inner(clk, data[6], 1'b1, violations[6]);

   initial begin
      $sdf_annotate("ivltests/setuphold_sdf_signed_split.sdf", tb);
      #700 data[2] = 1; // Exactly setup ticks before the clock: valid.
      #120 begin
         data[1] = 1;
         data[3] = 1;
         data[4] = 1;
      end
      #20 data[3] = 0;
      #39 data[6] = 1; // One tick inside the hold cutoff: violation.
      #1 data[5] = 1;  // Exactly the hold cutoff: valid.
      #40 begin
         data[0] = 1;  // Too near the clock to be inside the signed window.
         data[3] = 1;  // The earlier edge still lies inside the window.
      end
      #80 clk = 1;
      #1;
      if (violations !== 7'b1001010)
         $fatal(1, "Unexpected signed timing notifiers: %b", violations);
      $display("PASSED");
      $finish;
   end
endmodule
