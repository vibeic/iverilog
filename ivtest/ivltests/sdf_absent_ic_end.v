// An SDF INTERCONNECT whose source, destination, or both name an
// instance absent from the design is reported -- each missing end on its
// own -- and skipped, and the annotation continues. The last
// INTERCONNECT (u0.Z -> u1.A, 0.5) is valid and must still land: z rises
// 1.0 (u0) + 0.5 + 2.0 (u1, annotated) = 3.5 after a.
`timescale 1ns/1ps

module tb;
  reg a;
  wire z;
  real t0;

  top dut(.a(a), .z(z));

  initial begin
    $sdf_annotate("ivltests/sdf_absent_ic_end.sdf", dut);
    a = 1'b0;
    #10 t0 = $realtime;
    a = 1'b1;
    @(z) $display("z=%b after %0.1f", z, $realtime - t0);
    $finish(0);
  end
endmodule

module top(input wire a, output wire z);
  wire w;
  bcell u0 (.A(a), .Z(w));
  bcell u1 (.A(w), .Z(z));
endmodule

`celldefine
module bcell(input wire A, output wire Z);
  buf (Z, A);
  specify
    (A => Z) = (1.0, 1.0);
  endspecify
endmodule
`endcelldefine
