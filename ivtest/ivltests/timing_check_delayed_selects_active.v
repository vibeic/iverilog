// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ps
// Executable (unconditioned) checks whose delayed terminals are selects.
module ff(input CLK, D, RESET_B, output reg Q, output reg n_sh);
  wire [2:0] del;              // {reset, data, clock}
  initial n_sh = 0;
  always @(posedge del[0] or negedge del[2])
    if (!del[2]) Q <= 0;
    else Q <= del[1];
  specify
    $setuphold(posedge CLK, posedge D, 10, 10, n_sh,,, del[0], del[1]);
    $setuphold(posedge CLK, negedge D, 10, 10, n_sh,,, del[0], del[1]);
    $recrem(posedge RESET_B, posedge CLK, 1, 1, ,,, del[2], del[0]);
  endspecify
endmodule
module tb;
  reg clk = 0, d = 0, rb = 0;
  wire q, n;
  ff u(clk, d, rb, q, n);
  initial begin
    #20 rb = 1;
    #20 d = 1;
    #20 clk = 1;           // clean capture
    #1 if (q !== 1 || n !== 0) begin $display("FAILED capture q=%b n=%b", q, n); $finish(0); end
    #20 clk = 0; #20 d = 0;
    #5 clk = 1;            // setup violation toggles the notifier
    #1 if (n !== 1) begin $display("FAILED notifier n=%b", n); $finish(0); end
    rb = 0;
    #1 if (q !== 0) begin $display("FAILED reset q=%b", q); $finish(0); end
    $display("PASSED");
  end
endmodule
