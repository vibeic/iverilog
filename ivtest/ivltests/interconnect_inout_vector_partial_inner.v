`timescale 1ps/1ps
// The inout vector PAD[1:0] is driven only through PAD[1], by a weak
// per-bit driver, and PAD[0] is undriven. A strength-transparent
// projection would see that driver as a partial update and lose its
// strength in the port buffer, so with -ginterconnect the port stays
// joined through a tran exactly as without it: Z[2] reads We0/We1 and
// Z[1] reads HiZ. The per-bit interconnect delay on PAD[1] is refused
// with the normal SDF error and is not applied.
module partial_inner_drive(input A, inout [1:0] PAD);
  assign (weak0, weak1) PAD[1] = A;
endmodule
module partial_inner_chip(input A, output [3:0] Z);
  partial_inner_drive d(A, Z[2:1]);
endmodule
module top;
  reg A = 0;
  wire [3:0] Z;
  integer events = 0;
  partial_inner_chip dut(A, Z);
  task check(input [0:0] value);
    begin
      if (Z[1] !== 1'bz || $sformatf("%v", Z[1]) != "HiZ")
        $fatal(1, "FAIL undriven pad bit reads %v at %0t", Z[1], $time);
      if (Z[0] !== 1'bz || Z[3] !== 1'bz)
        $fatal(1, "FAIL unconnected bits %b at %0t", Z, $time);
      if (Z[2] !== value)
        $fatal(1, "FAIL driven pad bit reads %v at %0t", Z[2], $time);
      if (value === 1'b1 && $sformatf("%v", Z[2]) != "We1")
        $fatal(1, "FAIL driven pad bit strength %v at %0t", Z[2], $time);
      if (value === 1'b0 && $sformatf("%v", Z[2]) != "We0")
        $fatal(1, "FAIL driven pad bit strength %v at %0t", Z[2], $time);
    end
  endtask
  initial begin
    $sdf_annotate("ivltests/interconnect_inout_vector_partial_inner.sdf", dut);
    #1 check(1'b0);
    #99 A = 1;
    #1 check(1'b1);
    #99 A = 0;
    #1 check(1'b0);
    if (events != 2) $fatal(1, "FAIL pad bit saw %0d events", events);
    $display("PASSED");
    $finish(0);
  end
  always @(Z[2]) if ($time > 50) begin
    events = events + 1;
    if ($time != 100 && $time != 200)
      $fatal(1, "FAIL refused delay was applied: event at %0t", $time);
  end
endmodule
