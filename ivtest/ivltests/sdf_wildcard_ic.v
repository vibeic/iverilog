/*
 * Regression test for a wildcard cell instance, (INSTANCE *), carrying an
 * INTERCONNECT delay rather than an IOPATH.
 *
 * This covers the wildcard on the interconnect path specifically. Each
 * selected cell has to be handed its own copy of the SDF port names,
 * because resolving a port name splits it in place; sharing one copy
 * would leave every cell after the first with a truncated name and no
 * annotation.
 *
 * The design has two "pair" instances, each holding two buf_cell buffers
 * of specify delay 1 joined by a wire. The wildcard annotates the u1.y to
 * u2.a interconnect inside every pair with 9, so each output settles at
 * 1 + 9 + 1 = 11.
 *
 * Before the wildcard was honoured the entry was discarded and both
 * outputs settled at 1 + 0 + 1 = 2.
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

module top(output z1, output z2, input a);
  pair p1(z1, a);
  pair p2(z2, a);
endmodule

module tb;
  reg  a;
  wire z1, z2;
  reg  pass;
  time te, t1, t2;

  top dut(z1, z2, a);

  always @(z1) t1 = $time - te;
  always @(z2) t2 = $time - te;

  initial begin
    pass = 1'b1;
    a    = 1'b0;
    #10;   // let the initial x->0 settle out

    $sdf_annotate("ivltests/sdf_wildcard_ic.sdf", dut);
    te = $time; a = 1'b1; #30;

    if (t1 != 11) begin
      $display("FAILED: p1 delay %0d, expected 11", t1);
      pass = 1'b0;
    end
    if (t2 != 11) begin
      $display("FAILED: p2 delay %0d, expected 11", t2);
      pass = 1'b0;
    end

    if (pass) $display("PASSED");
    else      $display("FAILED");
  end
endmodule
