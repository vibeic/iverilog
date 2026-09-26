// An edge-sensitive module path written without an edge identifier,
//   (A => (Z:A))  and  ifnone (A => (Z:A)),
// is active on every transition of A (IEEE 1364), like the simple path
// (A => Z). It used to be generated as a posedge-only path, so A falling
// used the stale rise time and Z fell with zero delay. Checked with the
// specify delays (u1..u3) and with an edgeless SDF IOPATH (u4, u5).
`timescale 1ns/1ps

module tb;
  reg a;
  wire z1, z2, z3, z4, z5;

  xe u1 (.A(a), .Z(z1));
  xn u2 (.A(a), .Z(z2));
  xs u3 (.A(a), .Z(z3));
  xe u4 (.A(a), .Z(z4));
  xn u5 (.A(a), .Z(z5));

  initial begin
    $sdf_annotate("ivltests/modpath_edgeless.sdf", tb);
    $monitor("%.1f: a=%b z1=%b z2=%b z3=%b z4=%b z5=%b",
             $realtime, a, z1, z2, z3, z4, z5);
    a = 1'b0;
    #20 a = 1'b1;
    #20 a = 1'b0;
    #20 $finish(0);
  end
endmodule

`celldefine
module xe(input A, output Z);
  buf (Z, A);
  specify
    (A => (Z:A)) = (2, 3);
  endspecify
endmodule

module xn(input A, output Z);
  buf (Z, A);
  specify
    ifnone (A => (Z:A)) = (4, 5);
  endspecify
endmodule

module xs(input A, output Z);
  buf (Z, A);
  specify
    (A => Z) = (6, 7);
  endspecify
endmodule
`endcelldefine
