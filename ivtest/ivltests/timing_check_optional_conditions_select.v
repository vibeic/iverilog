// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// A skipped conditioned check whose terminals are bit selects (the sky130
// gpiov2 pad model: DM[2] -> dm_del[2]) still drives each declared bit.
`timescale 1ns/1ps
module pad(input HLD_H_N, ENABLE_H, input [2:0] DM, output [2:0] dm_seen);
  wire hld_h_n_del;
  wire [2:0] dm_del;
  reg notifier_dm;
  assign dm_seen = dm_del;
  specify
    $setuphold(negedge HLD_H_N, posedge DM[2], 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, hld_h_n_del, dm_del[2]);
    $setuphold(negedge HLD_H_N, negedge DM[1], 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, hld_h_n_del, dm_del[1]);
    $setuphold(negedge HLD_H_N, posedge DM[0], 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, hld_h_n_del, dm_del[0]);
  endspecify
endmodule

module tb;
  reg hld, en;
  reg [2:0] dm;
  wire [2:0] seen;
  pad u(hld, en, dm, seen);
  initial begin
    hld = 1; en = 1; dm = 3'b101;
    #1;
    if (seen !== 3'b101) begin
      $display("FAILED delayed vector not driven: %b", seen);
      $finish(0);
    end
    dm = 3'b010;
    #1;
    if (seen !== 3'b010) begin
      $display("FAILED delayed vector does not follow: %b", seen);
      $finish(0);
    end
    $display("PASSED");
    $finish(0);
  end
endmodule
