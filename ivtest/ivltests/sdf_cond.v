/*
 * Regression test for conditional SDF IOPATH annotation:
 *   (COND <expr> (IOPATH ...))   and   (CONDELSE (IOPATH ...)).
 *
 * These select a state-dependent (conditional) module path. Before the
 * fix both were parsed and then DISCARDED ("COND not supported." /
 * "CONDELSE not supported.", and silent unless SDF warnings were on), so
 * the annotated delay never reached the path -- a substantive hole for
 * real post-layout SDF, where state-dependent cell delays are routine.
 *
 * A COND annotates the if() path whose condition is the COND expression,
 * and a CONDELSE the ifnone path; neither touches the other kind (see
 * sdf_cond_ifnone in vvp_tests for the paired COND/CONDELSE form).
 *
 * All numbers are hand-computed. The cells buffer i to y with a specify
 * delay; the SDF then overrides it.
 *
 *   ca (cell_cond, single "if(c)" path):  COND     (IOPATH i y (7))
 *        c=1 rising:  base 1  ->  annotated 7                 (count==1: applied)
 *   cb (cell_condelse, single "ifnone" path): CONDELSE (IOPATH i y (5))
 *        rising:      base 2  ->  annotated 5                 (count==1: applied)
 *   cc (cell_amb, "if(c)" + "ifnone"):     COND c   (IOPATH i y (7))
 *        c=1 rising:  1  ->  7  (the if(c) path gets the COND value)
 *        c=0 falling: stays 3  (the ifnone path is not a COND c path)
 *   cd (cell_amb, same two paths):         plain    (IOPATH i y (7))
 *        c=1 rising:  1  ->  7  (plain IOPATH annotates BOTH matching paths)
 *
 * Before COND/CONDELSE support ca/cb read 1/2 (COND/CONDELSE dropped).
 * cc used to be skipped as ambiguous (1 and 3), since the two paths share
 * src/dst/edge and the path condition was not visible to the annotator.
 */
`timescale 1ns/1ns

module cell_cond(output y, input i, input c);
  reg yr; assign y = yr;
  always @(*) yr = i;
  specify
    if (c) (i => y) = 1;   // the ONLY path for i=>y
  endspecify
endmodule

module cell_condelse(output y, input i, input c);
  reg yr; assign y = yr;
  always @(*) yr = i;
  specify
    ifnone (i => y) = 2;   // the ONLY path for i=>y
  endspecify
endmodule

module cell_amb(output y, input i, input c);
  reg yr; assign y = yr;
  always @(*) yr = i;
  specify
    if (c) (i => y) = 1;   // two paths for i=>y, told apart by COND
    ifnone (i => y) = 3;
  endspecify
endmodule

module top(output ya, output yb, output yc, output yd, input i, input c);
  cell_cond     ca(.y(ya), .i(i), .c(c));
  cell_condelse cb(.y(yb), .i(i), .c(c));
  cell_amb      cc(.y(yc), .i(i), .c(c));
  cell_amb      cd(.y(yd), .i(i), .c(c));
endmodule

module tb;
  reg i, c;
  wire ya, yb, yc, yd;
  top dut(ya, yb, yc, yd, i, c);

  integer pass = 1;
  time te;
  time da, db, dc, dd;

  task expect_eq(input integer got, input integer exp, input [255:0] label);
    begin
      if (got !== exp) begin
        $display("FAILED: %0s delay %0d, expected %0d", label, got, exp);
        pass = 0;
      end
    end
  endtask

  initial begin
    i = 0; c = 1;
    #10;
    $sdf_annotate("ivltests/sdf_cond.sdf", dut);

    // Phase A: rising edge with c=1.
    te = $time; i = 1;
    fork
      begin @(posedge ya); da = $time - te; end
      begin @(posedge yb); db = $time - te; end
      begin @(posedge yc); dc = $time - te; end
      begin @(posedge yd); dd = $time - te; end
    join
    expect_eq(da, 7, "COND (count==1) c=1 rise");
    expect_eq(db, 5, "CONDELSE (count==1) rise");
    expect_eq(dc, 7, "COND c, if(c)+ifnone, c=1");
    expect_eq(dd, 7, "plain IOPATH companion annotates both, c=1");

    // Phase B: falling edge with c=0 -> cc's ifnone path (unchanged=3).
    #20;
    c = 0; #1;
    te = $time; i = 0;
    @(negedge yc); dc = $time - te;
    expect_eq(dc, 3, "COND c, if(c)+ifnone, c=0");

    if (pass) $display("PASSED");
    else      $display("FAILED");
    $finish;
  end
endmodule
