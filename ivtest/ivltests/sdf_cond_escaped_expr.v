// SDF COND on if() paths whose conditions name escaped identifiers.
//
// The condition of an if() path reaches the annotator as text. A port
// declared as \x&y  used to be written there as x&y, which reads as the
// expression x & y, so (COND x && y ...) was applied to the if(\x&y )
// path as well. The name is now written escaped on both sides (the SDF
// file spells it x\&y) and compared as one port.
//
//   u1: if(\x&y ), if(x && y) and ifnone for A -> Z.
//         only \x&y  high -> 5  (COND x\&y)
//         only x, y high  -> 7  (COND x && y)
//         neither         -> 9  (CONDELSE)
//   u2: if(\q"r ), if(\s\t ), if(\1a ) and ifnone for A -> Z: names with
//       a quote, a backslash and a leading digit.
//         \q"r  -> 11, \s\t  -> 12, \1a  -> 13, none -> 19
`timescale 1ns/1ps

module tb;
  reg a1, p, x, y, a2, q, s, d;
  wire z1, z2;
  real t0;

  xesc u1 (.A(a1), .\x&y (p), .x(x), .y(y), .Z(z1));
  xodd u2 (.A(a2), .\q"r (q), .\s\t (s), .\1a (d), .Z(z2));

  task pulse1(input vp, input vx, input vy);
    begin
      p = vp; x = vx; y = vy; #50;
      t0 = $realtime; a1 = 1; @(z1);
      $display("u1 x&y=%b x=%b y=%b: Z after %0.1f", p, x, y, $realtime - t0);
      #50 a1 = 0; #50;
    end
  endtask

  task pulse2(input vq, input vs, input vd);
    begin
      q = vq; s = vs; d = vd; #50;
      t0 = $realtime; a2 = 1; @(z2);
      $display("u2 q\"r=%b s\\t=%b 1a=%b: Z after %0.1f", q, s, d, $realtime - t0);
      #50 a2 = 0; #50;
    end
  endtask

  initial begin
    $sdf_annotate("ivltests/sdf_cond_escaped_expr.sdf", tb);
    a1 = 0; a2 = 0; p = 0; x = 0; y = 0; q = 0; s = 0; d = 0;
    #100;
    pulse1(1, 0, 0);
    pulse1(0, 1, 1);
    pulse1(0, 0, 0);
    pulse2(1, 0, 0);
    pulse2(0, 1, 0);
    pulse2(0, 0, 1);
    pulse2(0, 0, 0);
    $finish(0);
  end
endmodule

`celldefine
module xesc(input A, input \x&y , input x, input y, output Z);
  buf (Z, A);
  specify
    if (\x&y ) (A => Z) = (1,1);
    if (x && y) (A => Z) = (2,2);
    ifnone (A => Z) = (3,3);
  endspecify
endmodule

module xodd(input A, input \q"r , input \s\t , input \1a , output Z);
  buf (Z, A);
  specify
    if (\q"r ) (A => Z) = (1,1);
    if (!\s\t  == 1'b0) (A => Z) = (2,2);
    if (\1a ) (A => Z) = (3,3);
    ifnone (A => Z) = (4,4);
  endspecify
endmodule
`endcelldefine
