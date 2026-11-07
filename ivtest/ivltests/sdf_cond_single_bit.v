`timescale 1ps/1ps
module single_bit_cell #(parameter INDEX=0)(input A, input [INDEX:INDEX] C, output Z);
  buf (Z, A);
  initial begin
    #1;
    if (C[INDEX-1] !== 1'bx || C[INDEX+1] !== 1'bx)
      $fatal(1, "FAIL out-of-range singleton select");
  end
  specify
    if (C[INDEX]) (A => Z) = (11, 13);
  endspecify
endmodule

module single_compound_cell(input A, input [3:3] C, output Z);
  buf (Z, A);
  specify
    if (C[3] == 1'b1) (A => Z) = (11, 13);
  endspecify
endmodule

module single_bare_cell #(parameter INDEX=0)(input A, input [INDEX:INDEX] C, output Z);
  buf (Z, A);
  specify
    if (C) (A => Z) = (11, 13);
  endspecify
endmodule

module top;
  reg A = 0, C = 0;
  wire [4:0] Z;
  single_bit_cell #(.INDEX(0)) zero(A, C, Z[0]);
  single_bit_cell #(.INDEX(3)) nonzero(A, C, Z[1]);
  single_compound_cell compound(A, C, Z[2]);
  single_bare_cell #(.INDEX(0)) bare_zero(A, C, Z[3]);
  single_bare_cell #(.INDEX(3)) bare_nonzero(A, C, Z[4]);
  initial begin
    $sdf_annotate("ivltests/sdf_cond_single_bit.sdf", top);
    #10 C = 1;
    #90 A = 1;
    #100 A = 0;
    #100;
    $display("PASSED");
    $finish;
  end
  genvar i;
  for (i = 0; i < 5; i = i+1) begin: check_output
    integer events = 0;
    always @(Z[i]) if ($time > 50) begin
      events = events + 1;
      if (events == 1 && (Z[i] !== 1'b1 || $time != 107))
        $fatal(1, "FAIL cell %0d rise at %0t", i, $time);
      if (events == 2 && (Z[i] !== 1'b0 || $time != 209))
        $fatal(1, "FAIL cell %0d fall at %0t", i, $time);
      if (events > 2) $fatal(1, "FAIL cell %0d extra event at %0t", i, $time);
    end
    final if (events != 2) $fatal(1, "FAIL cell %0d observed %0d events", i, events);
  end
endmodule
