`timescale 1ps/1ps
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
    $sdf_annotate("ivltests/interconnect_sliced_concat.sdf", dut);
    #50 $sdf_annotate("ivltests/interconnect_sliced_concat.sdf", dut);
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
