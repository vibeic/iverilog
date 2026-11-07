`timescale 1ps/1ps
module source(input A, output [3:0] Z);
  assign (weak0, weak1) Z = {3'b000, A};
endmodule
module receiver(inout PAD, output Y);
  buf (Y, PAD);
endmodule
module top;
  reg A = 0;
  wire [3:0] Z;
  wire bad, good;
  integer bad_events = 0, good_events = 0;
  source s(A, Z);
  receiver wrong(Z[0], bad);
  receiver correct(Z[0], good);
  initial begin
    $sdf_annotate("ivltests/interconnect_directed_source_bit_wrong.sdf", top);
    $sdf_annotate("ivltests/interconnect_directed_source_bit_correct.sdf", top);
    #100 A = 1;
    #100 A = 0;
    #100;
    if (bad_events != 2 || good_events != 2) $fatal(1, "missing receiver events");
    $display("PASSED");
    $finish;
  end
  always @(wrong.PAD) if ($time > 50) begin
    bad_events = bad_events + 1;
    if (bad_events == 1 && (wrong.PAD !== 1'b1 || $time != 100))
      $fatal(1, "wrong-source annotation delayed rise at %0t", $time);
    if (bad_events == 2 && (wrong.PAD !== 1'b0 || $time != 200))
      $fatal(1, "wrong-source annotation delayed fall at %0t", $time);
    if (bad_events > 2) $fatal(1, "extra wrong-source receiver event");
  end
  always @(correct.PAD) if ($time > 50) begin
    good_events = good_events + 1;
    if (good_events == 1 && (correct.PAD !== 1'b1 || $time != 103))
      $fatal(1, "correct-source annotation rise at %0t", $time);
    if (good_events == 2 && (correct.PAD !== 1'b0 || $time != 205))
      $fatal(1, "correct-source annotation fall at %0t", $time);
    if (good_events > 2) $fatal(1, "extra correct-source receiver event");
  end
endmodule
