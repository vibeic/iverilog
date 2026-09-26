// An SDF that names an instance absent from the design (a CELL INSTANCE and an
// INTERCONNECT port on it) must be reported and skipped, and the simulation
// continue. vvp used to abort on the INTERCONNECT: "ERROR: NULL handle
// passed to vpi_scan." then vpi_iter.cc: vpi_scan: Assertion `0' failed.
`timescale 1ns/1ps

module tb;
  reg a;
  wire z;

  top dut(.a(a), .z(z));

  initial begin
    $sdf_annotate("ivltests/sdf_absent_instance.sdf", dut);
    a = 1'b0;
    #10 a = 1'b1;
    #10 $display("z=%b", z);
    $finish(0);
  end
endmodule

module top(input wire a, output wire z);
  bcell u0 (.A(a), .Z(z));
endmodule

`celldefine
module bcell(input wire A, output wire Z);
  buf (Z, A);
  specify
    (A => Z) = (1.0, 1.0);
  endspecify
endmodule
`endcelldefine
