/*
 * Regression test for $sdf_annotate scale_factors + scale_type.
 *
 * The SDF file gives an IOPATH delay triple (2:4:6). The scale_factors
 * ("min:typ:max" multipliers) and scale_type (which SDF corner the
 * multipliers apply to) arguments of $sdf_annotate scale the annotated
 * delay. We re-annotate the same scope three times and check the resulting
 * output transition delay is exactly the scaled value:
 *
 *   C1: select MAXIMUM, scale 2:2:2, FROM_MTM      -> max(6) * 2       = 12
 *   C2: select MAXIMUM, scale 1:1:5, FROM_MINIMUM  -> min(2) * 5(max)  = 10
 *   C3: no scale,       select TYPICAL             -> typ(4)           = 4
 *
 * C2 is the discriminating check: FROM_MINIMUM must take the base from the
 * min corner (2), not the selected max corner (6) -> 2*5=10, not 6*5=30.
 * C3 proves the scaling state resets between annotations.
 *
 * Before scale_factors/scale_type were honoured, all three produced the
 * unscaled selected value (6, 6, 4), so C1 and C2 failed.
 */
`timescale 1ns/1ns
module buf_cell(output y, input a);
  assign y = a;
  specify
    (a => y) = 1;
  endspecify
endmodule

module top(output y, input a);
  buf_cell u1(y, a);
endmodule

module tb;
  reg     a;
  wire    y;
  reg     pass;
  reg     armed;
  time    t_edge;
  integer expect_d;

  top dut(y, a);

  always @(y) begin
    if (armed) begin
      armed = 1'b0;
      if (($time - t_edge) != expect_d) begin
        $display("FAILED: delay %0d, expected %0d at t=%0t",
                 $time - t_edge, expect_d, $time);
        pass = 1'b0;
      end
    end
  end

  initial begin
    pass  = 1'b1;
    armed = 1'b0;
    a     = 1'b0;
    #5;

    // C1: MAXIMUM(6) * 2, FROM_MTM = 12
    $sdf_annotate("ivltests/sdf_scale.sdf", dut, , , "MAXIMUM", "2:2:2", "FROM_MTM");
    expect_d = 12; t_edge = $time; armed = 1'b1; a = 1'b1;
    #20;

    // C2: FROM_MINIMUM -> min(2) * max-slot-mult(5) = 10
    $sdf_annotate("ivltests/sdf_scale.sdf", dut, , , "MAXIMUM", "1:1:5", "FROM_MINIMUM");
    expect_d = 10; t_edge = $time; armed = 1'b1; a = 1'b0;
    #20;

    // C3: no scale args -> TYPICAL(4), scaling must have reset
    $sdf_annotate("ivltests/sdf_scale.sdf", dut, , , "TYPICAL");
    expect_d = 4; t_edge = $time; armed = 1'b1; a = 1'b1;
    #20;

    if (pass) $display("PASSED");
    else      $display("FAILED");
  end
endmodule
