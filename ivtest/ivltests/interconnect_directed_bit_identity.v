`timescale 1ps/1ps
module pad(input A, inout PAD);
  buf (PAD, A);
endmodule
module chip(input A, output [1:0] Z);
  pad p(A, Z[1]);
  pad q(A, Z[0]);
endmodule
module top;
  reg A = 0;
  wire [1:0] bad, good;
  chip wrong(A, bad);
  chip correct(A, good);
  initial begin
    $sdf_annotate("ivltests/interconnect_directed_bit_identity_wrong.sdf", wrong);
    $sdf_annotate("ivltests/interconnect_directed_bit_identity_correct.sdf", correct);
    #100 A = 1;
    #100 A = 0;
    #100;
    $display("PASSED");
    $finish;
  end
  for (genvar bit_index = 0; bit_index < 2; bit_index = bit_index + 1) begin: check_bit
    integer bad_events = 0, good_events = 0;
    always @(bad[bit_index]) if ($time > 50) begin
      bad_events = bad_events + 1;
      if (bad_events == 1 && (bad[bit_index] !== 1'b1 || $time != 100))
        $fatal(1, "wrong-bit annotation delayed rise bit %0d at %0t", bit_index, $time);
      if (bad_events == 2 && (bad[bit_index] !== 1'b0 || $time != 200))
        $fatal(1, "wrong-bit annotation delayed fall bit %0d at %0t", bit_index, $time);
      if (bad_events > 2) $fatal(1, "extra wrong-bit event");
    end
    always @(good[bit_index]) if ($time > 50) begin
      good_events = good_events + 1;
      if (good_events == 1 && (good[bit_index] !== 1'b1 || $time != 100 + 3*bit_index))
        $fatal(1, "correct annotation rise bit %0d at %0t", bit_index, $time);
      if (good_events == 2 && (good[bit_index] !== 1'b0 || $time != 200 + 5*bit_index))
        $fatal(1, "correct annotation fall bit %0d at %0t", bit_index, $time);
      if (good_events > 2) $fatal(1, "extra correct event");
    end
    final if (bad_events != 2 || good_events != 2)
      $fatal(1, "missing events bit %0d bad=%0d good=%0d", bit_index, bad_events, good_events);
  end
endmodule
