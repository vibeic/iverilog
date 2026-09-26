// An SDF INTERCONNECT whose load is an INOUT port (a top-level input, or an
// inout the testbench drives, wired to a bidirectional pad terminal whose
// pad only receives) carries its delay. Nothing inside the pads drives
// PAD, so -ginterconnect gives each inout port a buffer from the outside
// in, including the top-level inout port b, whose inside is proven
// undriven once the pad port on it has been given its buffer.
`timescale 1ns/1ps

module tb;
  reg a, rb;
  wire b, y, z;

  assign b = rb;

  top dut(.a(a), .b(b), .y(y), .z(z));

  initial begin
    $sdf_annotate("ivltests/interconnect_inout_in.sdf", dut);
    $monitor("%.3f: a=%b b=%b y=%b z=%b", $realtime, a, b, y, z);
    a = 1'b0;
    rb = 1'b1;
    #10 a = 1'b1;
    #10 rb = 1'b0;
    #10 rb = 1'bz;
    #10 $finish(0);
  end
endmodule

module top(input wire a, inout wire b, output wire y, output wire z);
  inpad u_pa (.PAD(a), .Y(y));
  inpad u_pb (.PAD(b), .Y(z));
endmodule

module inpad(inout wire PAD, output wire Y);
  buf (Y, PAD);
endmodule
