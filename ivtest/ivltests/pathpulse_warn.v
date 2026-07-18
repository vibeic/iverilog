/*
 * PATHPULSE$ is accepted by the parser and then discarded: module path
 * pulse control is not implemented. It used to be discarded SILENTLY,
 * which is the worst outcome -- a user writes PATHPULSE$ to widen the
 * pulse limit on a post-layout netlist, the compile is clean, and the
 * simulation quietly behaves as though the declaration were absent.
 *
 * This test pins the diagnostic that now says so, through the
 * iverilog-stderr gold file. It also demonstrates, at run time, the
 * behaviour the warning is describing: PATHPULSE$ = (1,1) asks for a
 * reject limit of 1, under which a 5ns pulse on a path of delay 10 would
 * propagate, but because the declaration is ignored the default limit
 * (the path delay) applies and the pulse is filtered out. The output
 * therefore never leaves 0 after the initial settle.
 *
 * When PATHPULSE$ is implemented this test is expected to change: the
 * warning goes away and the pulse propagates. That is the point -- the
 * gold file makes the unimplemented state explicit instead of silent.
 */
`timescale 1ns/1ns
module m(output y, input a);
  assign y = a;
  specify
    specparam PATHPULSE$ = (1,1);
    (a => y) = 10;
  endspecify
endmodule

module tb;
  reg  a;
  wire y;
  integer transitions;

  m u(y, a);

  always @(y) transitions = transitions + 1;

  initial begin
    transitions = 0;
    a = 1'b0;
    #30;                 // initial x->0 settles at t=10

    a = 1'b1; #5; a = 1'b0;   // 5ns pulse, narrower than the 10ns delay
    #40;

    // One transition only: the initial settle. The pulse was filtered,
    // because the PATHPULSE$ that asked for it to survive is ignored.
    if (transitions == 1) $display("PASSED");
    else $display("FAILED: %0d transitions, expected 1", transitions);
  end
endmodule
