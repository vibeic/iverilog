// An SDF INTERCONNECT on an inout port that is driven from both sides (the
// pad drives the top-level inout io, and so does the testbench) cannot be
// carried by a directed buffer, and vvp has no bidirectional delay element.
// The port keeps its direct connection, the delay is reported and ignored,
// and the values - contention and high impedance included - are those of
// an undelayed simulation.
`timescale 1ns/1ps

module tb;
  reg a, oe, rio;
  wire io, y;

  assign io = rio;

  top dut(.a(a), .oe(oe), .io(io), .y(y));

  initial begin
    $sdf_annotate("ivltests/interconnect_inout_bidir.sdf", dut);
    $monitor("%.3f: a=%b oe=%b rio=%b io=%v y=%b", $realtime, a, oe, rio, io, y);
    a = 1'b0; oe = 1'b1; rio = 1'bz;
    #10 a = 1'b1;
    #10 rio = 1'b0;
    #10 oe = 1'b0;
    #10 rio = 1'bz;
    #10 rio = 1'b1;
    #10 $finish(0);
  end
endmodule

module top(input wire a, input wire oe, inout wire io, output wire y);
  bipad u_pad (.A(a), .OE(oe), .PAD(io), .Y(y));
endmodule

module bipad(input wire A, input wire OE, inout wire PAD, output wire Y);
  bufif1 (PAD, A, OE);
  buf (Y, PAD);
endmodule
