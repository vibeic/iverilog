/*
 * Regression test for $sdf_annotate mtm_spec (min:typ:max) selection.
 *
 * The SDF file gives an IOPATH delay triple (2:4:6). The optional mtm_spec
 * argument of $sdf_annotate selects which value of the triple is annotated,
 * independent of the compile-time -T selection (this test compiles with the
 * default, typ). We re-annotate the same scope three times asking for
 * MINIMUM, MAXIMUM and TYPICAL in turn, and check that the resulting output
 * transition delay is exactly 2, 6 and 4 respectively.
 *
 * Before the mtm_spec argument was honoured all three annotations produced
 * the typ delay (4), so the MINIMUM and MAXIMUM checks failed.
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
    #5;   // let the initial x->0 settle out before arming

    // MINIMUM -> delay 2
    $sdf_annotate("ivltests/sdf_mtm.sdf", dut, , , "MINIMUM");
    expect_d = 2; t_edge = $time; armed = 1'b1; a = 1'b1;
    #10;

    // MAXIMUM -> delay 6
    $sdf_annotate("ivltests/sdf_mtm.sdf", dut, , , "MAXIMUM");
    expect_d = 6; t_edge = $time; armed = 1'b1; a = 1'b0;
    #10;

    // TYPICAL -> delay 4
    $sdf_annotate("ivltests/sdf_mtm.sdf", dut, , , "TYPICAL");
    expect_d = 4; t_edge = $time; armed = 1'b1; a = 1'b1;
    #10;

    if (pass) $display("PASSED");
    else      $display("FAILED");
  end
endmodule
