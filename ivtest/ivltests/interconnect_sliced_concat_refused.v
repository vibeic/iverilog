`timescale 1ps/1ps
// A refusal case, kept as one on purpose. The record p1.PAD Z[5] is
// valid: p1 drives W[1], and Z = {W[3:0], W[7:4]} carries it to Z[5].
// But the delay needs a link that carries that one bit to that one
// load, and there is none: the link into the concatenation carries
// W[3:0], four bits, so a one-bit delay there would also delay W[0],
// W[2] and W[3]; the only one-bit link, p1's own port buffer, feeds
// every load of W[1], not just Z[5]. Binding the record would need a
// per-bit delay element, which vvp does not have. The annotation is
// refused with the normal SDF error, as base does, and every bit of Z
// must keep its undelayed edges.
module sliced_concat_pad(input A, inout PAD);
  buf (PAD, A);
endmodule
module sliced_concat_chip(input A, output [7:0] Z);
  wire [7:0] W;
  sliced_concat_pad p0(A, W[0]);
  sliced_concat_pad p1(A, W[1]);
  sliced_concat_pad p2(A, W[2]);
  sliced_concat_pad p3(A, W[3]);
  sliced_concat_pad p4(A, W[4]);
  sliced_concat_pad p5(A, W[5]);
  sliced_concat_pad p6(A, W[6]);
  sliced_concat_pad p7(A, W[7]);
  assign Z = {W[3:0], W[7:4]};
endmodule
module top;
  reg A = 0;
  wire [7:0] Z;
  sliced_concat_chip dut(A, Z);
  initial begin
    $sdf_annotate("ivltests/interconnect_sliced_concat_refused.sdf", dut);
    #50 $sdf_annotate("ivltests/interconnect_sliced_concat_refused.sdf", dut);
    #50 A = 1;
    #100 A = 0;
    #100;
    $display("PASSED");
    $finish(0);
  end
  for (genvar i = 0; i < 8; i = i + 1) begin: checks
    integer events = 0;
    always @(Z[i]) if ($time > 50) begin
      events = events + 1;
      if (events == 1 && (Z[i] !== 1'b1 || $time != 100))
        $fatal(1, "FAIL rise after refused annotation, bit %0d at %0t", i, $time);
      if (events == 2 && (Z[i] !== 1'b0 || $time != 200))
        $fatal(1, "FAIL fall after refused annotation, bit %0d at %0t", i, $time);
      if (events > 2) $fatal(1, "FAIL extra event on bit %0d", i);
    end
    final if (events != 2) $fatal(1, "FAIL missing event on bit %0d", i);
  end
endmodule
