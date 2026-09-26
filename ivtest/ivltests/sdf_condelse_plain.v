// SDF CONDELSE on an arc that has an unconditional path and if() paths
// but no ifnone path.
//
// CONDELSE (IEEE 1497) sets the default delay of a state-dependent arc,
// the one used when no condition holds. IEEE 1364-2005 14.2.4.3 does not
// allow an ifnone and an unconditional path for the same arc, and when
// there is no ifnone the unconditional path is the one that applies when
// no if() condition holds, so CONDELSE annotates it. (The unconditional
// path is also active while a condition holds; the simulator then uses
// the smaller delay, as for the unannotated model.)
//
//   u1: (A => Z) and if(C) (A => Z).   COND C -> 7, CONDELSE -> 9
//         C=0: 9 (unconditional path)   C=1: 7 (min of 7 and 9)
//   u2: the same with an edge: (posedge CK => (Q:D)) and
//       if(C) (posedge CK => (Q:D)).   COND C -> 17, CONDELSE -> 19
`timescale 1ns/1ps

module tb;
  reg a, c, ck, d;
  wire z, q;
  real t0;

  xp  u1 (.A(a), .C(c), .Z(z));
  xpe u2 (.CK(ck), .D(d), .C(c), .Q(q));

  task run(input vc);
    begin
      c = vc; #50;
      t0 = $realtime; a = 1; @(z);
      $display("u1 C=%b: Z rise after %0.1f", c, $realtime - t0);
      #50;
      t0 = $realtime; a = 0; @(z);
      $display("u1 C=%b: Z fall after %0.1f", c, $realtime - t0);
      #50 d = ~d; #50;
      t0 = $realtime; ck = 1; @(q);
      $display("u2 C=%b: Q after %0.1f", c, $realtime - t0);
      #50 ck = 0; #50;
    end
  endtask

  initial begin
    $sdf_annotate("ivltests/sdf_condelse_plain.sdf", tb);
    a = 0; c = 0; ck = 0; d = 0;
    #100;
    run(0);
    run(1);
    $finish(0);
  end
endmodule

`celldefine
module xp(input A, input C, output Z);
  buf (Z, A);
  specify
    (A => Z) = (1,1);
    if (C) (A => Z) = (2,2);
  endspecify
endmodule

module xpe(input CK, input D, input C, output reg Q);
  initial Q = 1'b0;
  always @(posedge CK) Q <= D;
  specify
    (posedge CK => (Q:D)) = (1,1);
    if (C) (posedge CK => (Q:D)) = (2,2);
  endspecify
endmodule
`endcelldefine
