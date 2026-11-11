`include "ivltests/interconnect_output_alias_check.vh"

module scalar_alias_source(input wire D, output wire Z);
  assign (weak1, weak0) Z = D;
endmodule

module scalar_alias_tie(output wire ZN);
  assign ZN = 1'b0;
endmodule

module scalar_alias_wrapper(
  input wire D,
  output wire Y, A, B, C
);
  wire raw, low, shared;
  scalar_alias_source source(D, raw);
  scalar_alias_tie tie_cell(low);
  assign shared = raw;
  assign Y = shared;
  assign A = shared;
  assign B = shared;
  assign C = low;
endmodule

module top;
  wire D, Y, A, B, C;
  alias_scalar_stim stimulus(D);
  scalar_alias_wrapper dut(D, Y, A, B, C);

  initial $sdf_annotate("ivltests/interconnect_scalar_output_alias.sdf", dut);

  alias_event_check #(0, 2) delayed_y(Y);
  alias_event_check #(0, 5) delayed_a(A);
  alias_event_check #(0, 0) undelayed_b(B);
  alias_event_check #(0, 0) undelayed_source(dut.raw);
  alias_stable_check #(0) constant_c(C);

  initial begin
    #1;
    if ($sformatf("%v", dut.raw) != "WeX" || $sformatf("%v", Y) != "StX")
      $fatal(1, "alias baseline strength raw=%v Y=%v", dut.raw, Y);
    #179;
    if ($sformatf("%v", dut.raw) != "We0" || $sformatf("%v", Y) != "St0")
      $fatal(1, "alias final strength raw=%v Y=%v", dut.raw, Y);
    $display("PASSED");
    $finish(0);
  end
endmodule
