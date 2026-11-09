`timescale 1ns/1ps
// Scalar constant outputs connected by explicit assignments to vector bits
// retain BUFZ nodes before the output concatenation. Dynamic sources use the
// same route and check that every bit receives only its own annotated delay.
module output_alias_source(input D, output Z);
  assign Z = D;
endmodule
module output_alias_constant(output Z);
  assign Z = 1'b0;
endmodule
module output_alias_wrapper(input [2:0] D, output [2:0] Y, C);
  wire a, b, c, ca, cb, cc;
  output_alias_source s0(D[0], a), s1(D[1], b), s2(D[2], c);
  output_alias_constant c0(ca), c1(cb), c2(cc);
  assign Y[0] = a; assign Y[1] = b; assign Y[2] = c;
  assign C[0] = ca; assign C[1] = cb; assign C[2] = cc;
endmodule
module top;
  reg [2:0] D = 0;
  wire [2:0] Y, C;
  output_alias_wrapper dut(D, Y, C);
  initial begin
    $sdf_annotate("ivltests/interconnect_continuous_output_alias.sdf", dut);
    #10;
    if (Y !== 0 || C !== 0) $fatal(1, "initial outputs %b %b", Y, C);
    D = 7;
    #1;
    if (Y !== 0) $fatal(1, "output changed before its delay: %b", Y);
    #1.1;
    if (Y !== 1) $fatal(1, "bit zero delay: %b", Y);
    #1;
    if (Y !== 3) $fatal(1, "bit one delay: %b", Y);
    #1;
    if (Y !== 7) $fatal(1, "bit two delay: %b", Y);
    #5;
    D = 3'b0zx;
    #1;
    if (Y !== 7) $fatal(1, "fall changed before delay: %b", Y);
    #1.1;
    if (Y !== 3'b11x) $fatal(1, "X transition delay: %b", Y);
    #1;
    if (Y !== 3'b1zx) $fatal(1, "Z transition delay: %b", Y);
    #1;
    if (Y !== 3'b0zx || C !== 0) $fatal(1, "final outputs: %b %b", Y, C);
    $display("PASSED");
    $finish(0);
  end
endmodule
