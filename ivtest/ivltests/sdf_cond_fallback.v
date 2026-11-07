// SDF COND matching on scalar and vector-bit if() paths. Unmatched
// comparable conditions receive an error and preserve the path delays.
//
// A COND that is comparable but is the condition of no if() path must
// not be applied to such a path just because it is the only one left:
// the annotator cannot know that it is the path meant. Only a COND
// expression that cannot itself be evaluated (here: more ports than
// the matcher tabulates) still falls back on a lone if() path, with a
// warning.
//
//   u1: if(V[0]) + ifnone.        COND B       -> skipped, stays 1
//                                 CONDELSE     -> ifnone 9
//   u2: if(C) + if(V[0]) + ifnone. COND D      -> skipped, stays 1/2
//                                 COND C       -> if(C) 7
//   u3: if(a0&...&a16) + ifnone.  COND a0&&...&&a16 (17 ports, cannot
//                                 be evaluated) -> the lone if() path 21
`timescale 1ns/1ps

module tb;
  reg a, b, c, d;
  reg [1:0] v;
  reg [16:0] w;
  wire z1, z2, z3;
  real t0;

  xv  u1 (.A(a), .B(b), .V(v), .Z(z1));
  xvc u2 (.A(a), .C(c), .D(d), .V(v), .Z(z2));
  x17 u3 (.A(a), .a0(w[0]), .a1(w[1]), .a2(w[2]), .a3(w[3]), .a4(w[4]), .a5(w[5]), .a6(w[6]), .a7(w[7]), .a8(w[8]), .a9(w[9]), .a10(w[10]), .a11(w[11]), .a12(w[12]), .a13(w[13]), .a14(w[14]), .a15(w[15]), .a16(w[16]),
           .Z(z3));

  initial begin
    $sdf_annotate("ivltests/sdf_cond_fallback.sdf", tb);
    a = 0; b = 1; c = 0; d = 1; v = 2'b01; w = 17'h1ffff;
    #100;
    t0 = $realtime; a = 1;
    fork
      begin @(z1); $display("u1 V[0]=1 B=1: Z after %0.1f", $realtime - t0); end
      begin @(z2); $display("u2 V[0]=1 C=0 D=1: Z after %0.1f", $realtime - t0); end
      begin @(z3); $display("u3 all 17 high: Z after %0.1f", $realtime - t0); end
    join
    #100 a = 0; #100;
    v = 2'b00; c = 1; #100;
    t0 = $realtime; a = 1;
    fork
      begin @(z1); $display("u1 V[0]=0: Z after %0.1f", $realtime - t0); end
      begin @(z2); $display("u2 V[0]=0 C=1: Z after %0.1f", $realtime - t0); end
    join
    $finish(0);
  end
endmodule

`celldefine
module xv(input A, input B, input [1:0] V, output Z);
  buf (Z, A);
  specify
    if (V[0]) (A => Z) = (1,1);
    ifnone (A => Z) = (3,3);
  endspecify
endmodule

module xvc(input A, input C, input D, input [1:0] V, output Z);
  buf (Z, A);
  specify
    if (C) (A => Z) = (2,2);
    if (V[0]) (A => Z) = (1,1);
    ifnone (A => Z) = (3,3);
  endspecify
endmodule

module x17(input A, input a0, input a1, input a2, input a3, input a4, input a5, input a6, input a7, input a8, input a9, input a10, input a11, input a12, input a13, input a14, input a15, input a16,
           output Z);
  buf (Z, A);
  specify
    if (a0&a1&a2&a3&a4&a5&a6&a7&a8&a9&a10&a11&a12&a13&a14&a15&a16)
      (A => Z) = (1,1);
    ifnone (A => Z) = (3,3);
  endspecify
endmodule
`endcelldefine
