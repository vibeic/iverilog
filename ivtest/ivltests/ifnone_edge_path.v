// An ifnone edge-sensitive module path is elaborated and SDF-annotatable.
// A cell library that writes
//   ifnone (posedge A => (Z:A)) = ...;
// must still get the SDF IOPATH delay for A -> Z, both when the SDF names
// no edge (it then matches every edge) and when it names one.
`timescale 1ns/1ps

module tb;
  reg a;
  wire z1, z2;

  top dut(.a(a), .z1(z1), .z2(z2));

  initial begin
    $monitor("%.3f: a=%b z1=%b z2=%b", $realtime, a, z1, z2);
    $sdf_annotate("ivltests/ifnone_edge_path.sdf", dut);
    a = 1'b0;
    #10 a = 1'b1;
    #10 a = 1'b0;
    #10 $finish(0);
  end
endmodule

module top(input wire a, output wire z1, output wire z2);
  xcell u1 (.A(a), .Z(z1));
  xcell u2 (.A(a), .Z(z2));
endmodule

`celldefine
module xcell(input wire A, output wire Z);
  buf (Z, A);

  specify
    ifnone (posedge A => (Z:A)) = (1.0, 1.0);
    ifnone (negedge A => (Z:A)) = (1.0, 1.0);
  endspecify
endmodule
`endcelldefine
