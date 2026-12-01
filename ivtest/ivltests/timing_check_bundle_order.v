// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Many standalone timing checks on one clock, as in a library flop: $width
// and $period under several case-equality and bare conditions, the reference
// of $setup/$hold and the data of $recovery/$removal. The violations, their
// order within a time step and the notifier must not depend on how the
// checks are delivered. Conditions change between edges, become X, and one
// condition is a zero-delay function of the clock read at a reset edge in the
// same time step as a clock edge.
`timescale 1ns/1ps
module flop(input CLK, input D, input RN, input SE, output reg Q);
  reg n = 0;
  wire en_a = RN & ~SE;
  wire en_b = RN & SE;
  wire en_c = ~RN;
  wire en_clk = ~CLK & RN;
  specify
    $width(posedge CLK &&& (en_a === 1'b1), 4, 0, n);
    $width(negedge CLK &&& (en_a === 1'b1), 4, 0, n);
    $setup(posedge D &&& (en_a === 1'b1), posedge CLK &&& (en_a === 1'b1), 2, n);
    $width(posedge CLK &&& (en_b === 1'b1), 6, 0, n);
    $setup(negedge D &&& (en_a === 1'b1), posedge CLK &&& (en_a === 1'b1), 2, n);
    $width(negedge CLK &&& (en_b === 1'b1), 6, 0, n);
    $period(posedge CLK &&& (en_a === 1'b1), 10, n);
    $width(posedge CLK &&& en_c, 3, 0, n);
    $hold(posedge CLK &&& (en_b === 1'b1), D &&& (en_b === 1'b1), 1, n);
    $period(negedge CLK &&& (en_b === 1'b0), 12, n);
    $recovery(posedge RN, posedge CLK, 3, n);
    $removal(posedge RN, posedge CLK, 2, n);
    $width(negedge RN &&& (en_clk === 1'b1), 2, 0, n);
    $width(negedge RN, 1, 0, n);
  endspecify
  always @(posedge CLK or negedge RN)
    if (!RN) Q <= 1'b0;
    else Q <= D;
  always @(n) $display("%0.3f notifier %b", $realtime, n);
endmodule

module tb;
  reg CLK = 0, D = 0, RN = 0, SE = 0;
  wire Q;
  flop u(CLK, D, RN, SE, Q);
  task pulse(input real high, input real low);
    begin
      #(high) CLK = 1'b0;
      #(low) CLK = 1'b1;
    end
  endtask
  initial begin
    #5 RN = 1'b1;
    #1.5 CLK = 1'b1;              // recovery/removal against the reset release
    pulse(5, 5);                  // legal under en_a
    D = 1'b1; #1 CLK = 1'b0;      // setup window and a short low phase
    #1 CLK = 1'b1;
    pulse(2, 6);                  // narrow high: $width under en_a
    SE = 1'b1;                    // switch to en_b
    pulse(5, 3);                  // narrow low under en_b, $period on negedge
    #0.5 D = 1'b0;                // hold window under en_b
    pulse(7, 7);
    SE = 1'bx;                    // conditions X: case equality false
    pulse(1, 1);
    CLK = 1'bx; #1 CLK = 1'b1;    // X clock edges
    pulse(2, 2);
    SE = 1'b0;
    #4 RN = 1'b0; CLK = 1'b0;     // reset and clock in one time step
    #1 RN = 1'b1;
    #0.5 RN = 1'b0;               // narrow reset pulse, en_c bare condition
    #1 RN = 1'b1;
    #1 CLK = 1'b1;
    pulse(2, 1);
    RN = 1'bx;                    // bare condition with X
    pulse(1, 1);
    #10 $display("%0.3f done Q=%b n=%b", $realtime, Q, u.n);
    $finish(0);
  end
endmodule
