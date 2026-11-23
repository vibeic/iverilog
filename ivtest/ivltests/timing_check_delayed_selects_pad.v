// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// The sky130 gpiov2 pad shape: conditioned checks on DM[i] with delayed
// terminals dm_del[i], and one delayed reference shared by all of them.
`timescale 1ns/1ps
module pad(input HLD_H_N, ENABLE_H, input [2:0] DM, output [2:0] dm_seen,
           output hld_seen);
  wire hld_h_n_del;
  wire [2:0] dm_del;
  reg notifier_dm;
  assign dm_seen = dm_del;
  assign hld_seen = hld_h_n_del;
  specify
    $setuphold(negedge HLD_H_N, posedge DM[2], 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, hld_h_n_del, dm_del[2]);
    $setuphold(negedge HLD_H_N, negedge DM[2], 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, hld_h_n_del, dm_del[2]);
    $setuphold(negedge HLD_H_N, posedge DM[1], 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, hld_h_n_del, dm_del[1]);
    $setuphold(negedge HLD_H_N, posedge DM[0], 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, hld_h_n_del, dm_del[0]);
    $setuphold(posedge DM[0], negedge HLD_H_N, 5, 5, notifier_dm,
               ENABLE_H==1'b1, ENABLE_H==1'b1, dm_del[0], hld_h_n_del);
  endspecify
endmodule

module tb;
  reg hld, en;
  reg [2:0] dm;
  wire [2:0] seen;
  wire hld_seen;
  pad u(hld, en, dm, seen, hld_seen);
  initial begin
    hld = 1; en = 1; dm = 3'b101;
    #1;
    if (seen !== 3'b101 || hld_seen !== 1'b1) begin
      $display("FAILED delayed terminals not driven: %b %b", seen, hld_seen);
      $finish(0);
    end
    dm = 3'b010; hld = 0;
    #1;
    if (seen !== 3'b010 || hld_seen !== 1'b0) begin
      $display("FAILED delayed terminals do not follow: %b %b", seen, hld_seen);
      $finish(0);
    end
    $display("PASSED");
  end
endmodule
