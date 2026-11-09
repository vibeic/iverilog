`include "ivltests/interconnect_output_alias_check.vh"

module as_source(input wire D, output wire Z);
  assign (weak1, weak0) Z = D;
endmodule

module as_wrapper(input wire D, output wire [1:0] Y);
  wire a;
  as_source s(D, a);
  assign Y[0] = a;
  assign Y[1] = 1'b0;
endmodule

module top;
  wire D;
  wire [1:0] Y;
  reg armed = 0;
  integer raw_count = 0;
  integer alias_count = 0;
  string raw_expected;
  string alias_expected;

  alias_scalar_stim stimulus(D);
  as_wrapper dut(D, Y);

  alias_event_check #(0, 0) raw_values(dut.a);
  alias_event_check #(0, 3) alias_values(Y[0]);
  alias_stable_check #(0) guard_bit(Y[1]);

  initial begin
    $sdf_annotate("ivltests/interconnect_output_alias_strength.sdf", dut);
    #1;
    if ($sformatf("%v", dut.a) != "WeX")
      $fatal(1, "raw baseline strength: %v", dut.a);
    if ($sformatf("%v", Y) != "St0_StX")
      $fatal(1, "alias baseline strengths: %v", Y);
    armed = 1;
  end

  // Scalar parent net after the child's output BUFT.
  always @(dut.a) if (armed) begin
    if (raw_count >= 5)
      $fatal(1, "extra raw strength event");
    case (raw_count)
      0,4: raw_expected = "We0";
      1: raw_expected = "We1";
      2: raw_expected = "HiZ";
      3: raw_expected = "WeX";
    endcase
    if ($realtime != 10 + 30*raw_count ||
        $sformatf("%v", dut.a) != raw_expected)
      $fatal(1, "raw event %0d at %0.3f: %v expected %s",
             raw_count, $realtime, dut.a, raw_expected);
    raw_count = raw_count + 1;
  end

  // Format the actual vector net, not a strength-reducing bit expression.
  always @(Y) if (armed) begin
    if (alias_count >= 5)
      $fatal(1, "extra alias strength event");
    case (alias_count)
      0,4: alias_expected = "St0_St0";
      1: alias_expected = "St0_St1";
      2: alias_expected = "St0_HiZ";
      3: alias_expected = "St0_StX";
    endcase
    if ($realtime != 13 + 30*alias_count ||
        $sformatf("%v", Y) != alias_expected)
      $fatal(1, "alias event %0d at %0.3f: %v expected %s",
             alias_count, $realtime, Y, alias_expected);
    alias_count = alias_count + 1;
  end

  initial begin
    #180;
    if (raw_count != 5 || alias_count != 5)
      $fatal(1, "strength counts %0d %0d, expected 5 5",
             raw_count, alias_count);
    $display("PASSED");
    $finish(0);
  end
endmodule
