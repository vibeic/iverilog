// SDF (COND <expr> (IOPATH ...)) and (CONDELSE (IOPATH ...)) on a cell
// that has an if() path and its ifnone default for the same arc.
//
// IEEE 1497 (SDF): COND annotates the path with that condition and
// CONDELSE the default path, the one used when no condition holds, which
// in Verilog is the ifnone path. Both used to be skipped here as "cannot
// disambiguate" (the two paths share src/dst/edge).
//
//   u1: if(C)+ifnone on both edges of A and on the simple path B -> Z.
//       C=1 uses the COND values, C=0 the CONDELSE values.
//   u2: three if() paths plus ifnone on posedge CK (a scan flip-flop
//       arc). The SDF writes the conditions differently from the model
//       (!S vs S==1'b0 and operand order on legacy expressions). The
//       supported scalar case-equality path preserves its source identity.
//   u3: the same cell, annotated from a second SDF file whose COND
//       legacy expressions use unary and bitwise operators. The
//       supported case-equality path uses the model's exact condition.
//       A COND no if() path has (E) is an SDF ERROR, not a guess.
//   u4: two if() paths whose conditions are vector bit selects, which
//       the annotator cannot compare: a COND there is still ambiguous,
//       so it is skipped with a warning and the delays stay 1.
`timescale 1ns/1ps

module tb;
  reg a, b, c, ck, s, t, e;
  reg [1:0] v;
  wire z1, q, q3, z4;
  real t0, d2, d3;

  xcl u1 (.A(a), .B(b), .C(c), .Z(z1));
  xff u2 (.CK(ck), .S(s), .T(t), .Q(q));
  xff u3 (.CK(ck), .S(s), .T(t), .Q(q3));
  xv  u4 (.A(e), .V(v), .Z(z4));

  task edge_a(input v);
    begin
      t0 = $realtime; a = v; @(z1);
      $display("A %s C=%b: Z after %0.1f", v ? "rise" : "fall", c, $realtime - t0);
      #100;
    end
  endtask

  task edge_b(input v);
    begin
      t0 = $realtime; b = v; @(z1);
      $display("B %s C=%b: Z after %0.1f", v ? "rise" : "fall", c, $realtime - t0);
      #100;
    end
  endtask

  task clock(input vs, input vt);
    begin
      s = vs; t = vt; #50;
      t0 = $realtime; ck = 1;
      fork
        begin @(q);  d2 = $realtime - t0; end
        begin @(q3); d3 = $realtime - t0; end
      join
      $display("CK S=%b T=%b: Q=%b after %0.1f (u2) %0.1f (u3)",
               s, t, q, d2, d3);
      #50 ck = 0; #50;
    end
  endtask

  initial begin
    $sdf_annotate("ivltests/sdf_cond_ifnone.sdf", tb);
    $sdf_annotate("ivltests/sdf_cond_ifnone_ops.sdf", tb);
    a = 0; b = 0; c = 1; ck = 0; s = 0; t = 0; e = 0; v = 2'b01;
    #100;
    edge_a(1); edge_a(0); edge_b(1); edge_b(0);
    c = 0; #100;
    edge_a(1); edge_a(0); edge_b(1); edge_b(0);

    clock(0, 1);  // !S &&  T       (rise)
    clock(1, 0);  //  S && !T       (fall)
    clock(1, 1);  //  S &&  T       (rise)
    clock(0, 0);  // no if() holds, the ifnone path (fall)

    t0 = $realtime; e = 1; @(z4);
    $display("E rise V=%b: Z after %0.1f", v, $realtime - t0);
    $finish(0);
  end
endmodule

`celldefine
module xcl(input A, input B, input C, output Z);
  xor (Z, A, B);
  specify
    if (C) (posedge A => (Z:A)) = (1,1);
    if (C) (negedge A => (Z:A)) = (1,1);
    ifnone (posedge A => (Z:A)) = (1,1);
    ifnone (negedge A => (Z:A)) = (1,1);
    if (C) (B => Z) = (1,1);
    ifnone (B => Z) = (1,1);
  endspecify
endmodule

// Q toggles on every rising CK; S and T only select the path delay.
module xff(input CK, input S, input T, output reg Q);
  initial Q = 1'b0;
  always @(posedge CK) Q <= ~Q;
  specify
    if (!S && T) (posedge CK => (Q:S)) = (1,1);
    if (S === 1'b1 && T === 1'b0) (posedge CK => (Q:S)) = (1,1);
    if (S & T) (posedge CK => (Q:S)) = (1,1);
    ifnone (posedge CK => (Q:S)) = (1,1);
  endspecify
endmodule

module xv(input A, input [1:0] V, output Z);
  buf (Z, A);
  specify
    if (V[0]) (A => Z) = (1,1);
    if (V[1]) (A => Z) = (1,1);
  endspecify
endmodule
`endcelldefine
