`timescale 1ps/1ps
// The source drives only Z[2:1], so its vector reaches the receivers
// through partial updates. A strength-transparent projection of such a
// vector would have to invent the bits it never received, so with
// -ginterconnect the receivers stay joined through a tran exactly as
// without it: the undriven Z[3] reads HiZ and the driven Z[2] reads
// St0/St1. The per-bit interconnect delays on those taps are refused
// with the normal SDF error and are not applied.
module partial_source(input A, output [3:0] Z);
  assign Z[2:1] = {2{A}};
endmodule
module partial_receiver(inout PAD, output Y);
  buf (Y, PAD);
endmodule
module top;
  reg A = 0;
  wire [3:0] Z;
  wire Y2, Y3;
  integer events = 0;
  partial_source s(A, Z);
  partial_receiver r3(Z[3], Y3);
  partial_receiver r2(Z[2], Y2);
  task check(input [0:0] value);
    begin
      if (r3.PAD !== 1'bz || $sformatf("%v", r3.PAD) != "HiZ")
        $fatal(1, "FAIL undriven bit reads %v at %0t", r3.PAD, $time);
      if (Z[3] !== 1'bz || Z[0] !== 1'bz)
        $fatal(1, "FAIL undriven source bits %b at %0t", Z, $time);
      if (r2.PAD !== value)
        $fatal(1, "FAIL driven bit reads %v at %0t", r2.PAD, $time);
      if (value === 1'b1 && $sformatf("%v", r2.PAD) != "St1")
        $fatal(1, "FAIL driven bit strength %v at %0t", r2.PAD, $time);
      if (value === 1'b0 && $sformatf("%v", r2.PAD) != "St0")
        $fatal(1, "FAIL driven bit strength %v at %0t", r2.PAD, $time);
    end
  endtask
  initial begin
    $sdf_annotate("ivltests/interconnect_inout_vector_partial_source.sdf", top);
    #1 check(1'b0);
    #99 A = 1;
    #1 check(1'b1);
    #99 A = 0;
    #1 check(1'b0);
    if (events != 2) $fatal(1, "FAIL receiver saw %0d events", events);
    $display("PASSED");
    $finish(0);
  end
  always @(r2.PAD) if ($time > 50) begin
    events = events + 1;
    if ($time != 100 && $time != 200)
      $fatal(1, "FAIL refused delay was applied: event at %0t", $time);
  end
endmodule
