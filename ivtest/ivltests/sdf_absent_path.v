// An SDF hierarchical path that is only partly present in the design is
// reported once, at the first missing part, and the record is skipped:
//   CELL INSTANCE x9.b0        x9 is not in tb.dut
//   CELL INSTANCE u2.x9.b0     x9 is not in tb.dut.u2
//   CELL INSTANCE u2.x9        x9 is not in tb.dut.u2 (the leaf)
//   CELL INSTANCE <140 x>.b0   a long missing part (no fixed-size buffer)
//   INTERCONNECT a u2.x9.A     x9 is not in tb.dut.u2
//   INTERCONNECT a x9.b0.A     x9 is not in tb.dut
// The valid records still land: z rises 0.5 (a -> u2.a) + 0.5
// (u2.a -> b0.A) + 2.0 (b0, annotated) = 3.0 after a.
`timescale 1ns/1ps

module tb;
  reg a;
  wire z;
  real t0;

  top dut(.a(a), .z(z));

  initial begin
    $sdf_annotate("ivltests/sdf_absent_path.sdf", dut);
    a = 1'b0;
    #10 t0 = $realtime;
    a = 1'b1;
    @(z) $display("z=%b after %0.1f", z, $realtime - t0);
    $finish(0);
  end
endmodule

module top(input wire a, output wire z);
  wrap u2 (.a(a), .z(z));
endmodule

module wrap(input wire a, output wire z);
  bcell b0 (.A(a), .Z(z));
endmodule

`celldefine
module bcell(input wire A, output wire Z);
  buf (Z, A);
  specify
    (A => Z) = (1.0, 1.0);
  endspecify
endmodule
`endcelldefine
