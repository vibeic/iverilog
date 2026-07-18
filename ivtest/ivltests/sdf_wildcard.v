/*
 * Regression test for the $sdf_annotate wildcard cell instance, (INSTANCE *).
 *
 * A wildcard names every instance of the celltype below the annotation
 * scope, rather than one instance path. Post-layout SDF leans on this to
 * annotate a whole cell type in one entry.
 *
 * The design has three buf_cell instances: two directly in top (u1, u2)
 * and one nested a level down (m1.u3), so the wildcard must also reach
 * instances below the immediate scope. Each cell carries a specify path
 * delay of 1, which the annotation overrides.
 *
 * Checks, all against hand-computed delays:
 *   default    - no annotation yet, every cell uses the specify delay 1
 *   wildcard   - (INSTANCE *) sets all three, including the nested one, to 7
 *   explicit   - (INSTANCE u1) then sets only u1 to 3, leaving u2 and m1.u3
 *                at 7, which shows the wildcard did not make the selection
 *                sticky and that a single instance path still selects one cell
 *
 * Before the wildcard was honoured the annotation was discarded, so all
 * three cells stayed at the specify delay 1 and the wildcard check failed.
 */
`timescale 1ns/1ns
module buf_cell(output y, input a);
  assign y = a;
  specify
    (a => y) = 1;
  endspecify
endmodule

module mid(output y, input a);
  buf_cell u3(y, a);
endmodule

module top(output y1, output y2, output y3, input a);
  buf_cell u1(y1, a);
  buf_cell u2(y2, a);
  mid      m1(y3, a);
endmodule

module tb;
  reg  a;
  wire y1, y2, y3;
  reg  pass;
  time te, t1, t2, t3;

  top dut(y1, y2, y3, a);

  always @(y1) t1 = $time - te;
  always @(y2) t2 = $time - te;
  always @(y3) t3 = $time - te;

  task check;
    input integer e1;
    input integer e2;
    input integer e3;
    input [8*16:1] tag;
    begin
      if (t1 != e1) begin
        $display("FAILED: %0s: u1 delay %0d, expected %0d", tag, t1, e1);
        pass = 1'b0;
      end
      if (t2 != e2) begin
        $display("FAILED: %0s: u2 delay %0d, expected %0d", tag, t2, e2);
        pass = 1'b0;
      end
      if (t3 != e3) begin
        $display("FAILED: %0s: m1.u3 delay %0d, expected %0d", tag, t3, e3);
        pass = 1'b0;
      end
    end
  endtask

  initial begin
    pass = 1'b1;
    a    = 1'b0;
    #10;   // let the initial x->0 settle out

    // No annotation yet: every cell uses its specify delay of 1.
    te = $time; a = 1'b1; #20;
    check(1, 1, 1, "default");

    // Wildcard: all three buf_cell instances, nested one included.
    $sdf_annotate("ivltests/sdf_wildcard.sdf", dut);
    te = $time; a = 1'b0; #20;
    check(7, 7, 7, "wildcard");

    // Explicit instance path still selects exactly one cell.
    $sdf_annotate("ivltests/sdf_wildcard_u1.sdf", dut);
    te = $time; a = 1'b1; #20;
    check(3, 7, 7, "explicit");

    if (pass) $display("PASSED");
    else      $display("FAILED");
  end
endmodule
