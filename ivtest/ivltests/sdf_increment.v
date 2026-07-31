/*
 * Regression test for the SDF (INCREMENT ...) delay definition.
 *
 * SDF distinguishes two delay definitions: (ABSOLUTE ...) replaces the
 * delay already on the path, while (INCREMENT ...) adds to it. Both were
 * parsed into the same action, so an increment overwrote instead of
 * adding and the annotated design ran with the wrong delays.
 *
 * All checks are hand-computed over a buffer whose specify delay is 1:
 *   ABSOLUTE 4    -> 4      (replaces the specify delay)
 *   INCREMENT 5   -> 9      (adds to the 4 just annotated, NOT to the
 *                            original 1, and not a replacing 5)
 *   ABSOLUTE 2    -> 2      (replaces again, so the increment state did
 *                            not leak into the following annotation)
 *
 * The interconnect half of the same flag is checked too, on a pair of
 * buffers of specify delay 1 joined by a wire whose interconnect delay
 * starts at 0. The same INCREMENT file is applied twice:
 *   first apply    -> 1 + 3 + 1 = 5
 *   second apply   -> 1 + 6 + 1 = 8   (3 added again; a replacing
 *                                      annotation would sit at 5)
 *
 * Before the fix the increment rows read 5, 5 and 5 respectively.
 */
`timescale 1ns/1ns
module buf_cell(output y, input a);
  assign y = a;
  specify
    (a => y) = 1;
  endspecify
endmodule

module pair(output z, input a);
  wire w;
  buf_cell u1(w, a);
  buf_cell u2(z, w);
endmodule

module top(output y, output z, input a);
  buf_cell b1(y, a);
  pair     p1(z, a);
endmodule

module tb;
  reg  a;
  wire y, z;
  reg  pass;
  time te, ty, tz;

  top dut(y, z, a);

  always @(y) ty = $time - te;
  always @(z) tz = $time - te;

  task check_y;
    input integer expect_d;
    input [8*16:1] tag;
    begin
      if (ty != expect_d) begin
        $display("FAILED: %0s: iopath delay %0d, expected %0d", tag, ty, expect_d);
        pass = 1'b0;
      end
    end
  endtask

  task check_z;
    input integer expect_d;
    input [8*16:1] tag;
    begin
      if (tz != expect_d) begin
        $display("FAILED: %0s: interconnect path delay %0d, expected %0d",
                 tag, tz, expect_d);
        pass = 1'b0;
      end
    end
  endtask

  initial begin
    pass = 1'b1;
    a    = 1'b0;
    #10;   // let the initial x->0 settle out

    // ABSOLUTE replaces the specify delay of 1.
    $sdf_annotate("ivltests/sdf_increment_abs4.sdf", dut);
    te = $time; a = 1'b1; #20;
    check_y(4, "absolute");

    // INCREMENT adds to the 4 that is now on the path.
    $sdf_annotate("ivltests/sdf_increment_inc5.sdf", dut);
    te = $time; a = 1'b0; #20;
    check_y(9, "increment");

    // ABSOLUTE replaces again: no increment state left over.
    $sdf_annotate("ivltests/sdf_increment_abs2.sdf", dut);
    te = $time; a = 1'b1; #20;
    check_y(2, "absolute again");

    // Interconnect increment, starting from an interconnect delay of 0.
    $sdf_annotate("ivltests/sdf_increment_ic.sdf", dut);
    te = $time; a = 1'b0; #20;
    check_z(5, "ic increment");

    // Applying it again adds another 3.
    $sdf_annotate("ivltests/sdf_increment_ic.sdf", dut);
    te = $time; a = 1'b1; #20;
    check_z(8, "ic increment x2");

    if (pass) $display("PASSED");
    else      $display("FAILED");
  end
endmodule
