// An SDF INTERCONNECT whose driver is an INOUT port (a bidirectional pad
// terminal wired to a top-level output) must carry its delay, as the one from
// an output port does. Today -ginterconnect isolates only input and output
// ports, so this is refused: "Could not find intermodpath!".
`timescale 1ns/1ps

module tb;
  reg a;
  wire p, q;

  top dut(.a(a), .p(p), .q(q));

  initial begin
    $monitor("%.3f: a=%b p=%b q=%b", $realtime, a, p, q);
    $sdf_annotate("ivltests/interconnect_inout.sdf", dut);
    a = 1'b0;
    #10 a = 1'b1;
    #10 $finish(0);
  end
endmodule

module top(input wire a, output wire p, output wire q);
  wire one = 1'b1;
  padcell u_pad (.A(a), .OE(one), .PAD(p));
  outcell u_o (.A(a), .Z(q));
endmodule

module padcell(input wire A, input wire OE, inout wire PAD);
  bufif1 (PAD, A, OE);
endmodule

module outcell(input wire A, output wire Z);
  buf (Z, A);
endmodule
