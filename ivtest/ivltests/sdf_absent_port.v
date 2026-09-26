// An SDF INTERCONNECT naming a port that the design does not have, on an
// instance it does have, is reported as an SDF ERROR and skipped, and the
// annotation continues with the next record:
//   u0.Q     no port Q on u0
//   np.A     np is an instance of a module with no ports at all
//   u0.A[3]  no bit 3 on the scalar port A
// The last INTERCONNECT (u0.Z -> u1.A, 0.5) is valid and must still land:
// z rises 1.0 (u0) + 0.5 + 2.0 (u1, annotated) = 3.5 after a.
`timescale 1ns/1ps

module tb;
  reg a;
  wire z;
  real t0;

  top dut(.a(a), .z(z));

  initial begin
    $sdf_annotate("ivltests/sdf_absent_port.sdf", dut);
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
  noports np ();
endmodule

module noports;
endmodule

`celldefine
module bcell(input wire A, output wire Z);
  buf (Z, A);
  specify
    (A => Z) = (1.0, 1.0);
  endspecify
endmodule
`endcelldefine
