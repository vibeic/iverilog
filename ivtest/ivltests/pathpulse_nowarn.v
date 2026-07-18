/*
 * Proven-negative companion to pathpulse_warn: the same specify block
 * with the PATHPULSE$ declaration removed must compile SILENTLY.
 *
 * This is what makes the pathpulse_warn gold meaningful. Without it a
 * warning emitted unconditionally, or one attached to ordinary specify
 * blocks, would pass just as well. Here there is no stderr gold file,
 * which the harness treats as "expect empty", so any diagnostic at all
 * fails the test.
 */
`timescale 1ns/1ns
module m(output y, input a);
  assign y = a;
  specify
    (a => y) = 10;
  endspecify
endmodule

module tb;
  reg  a;
  wire y;
  time te, td;

  m u(y, a);

  always @(y) td = $time - te;

  initial begin
    a = 1'b0;
    #30;
    te = $time; a = 1'b1; #40;

    // Plain path delay still works: hand-computed 10.
    if (td == 10) $display("PASSED");
    else $display("FAILED: delay %0d, expected 10", td);
  end
endmodule
