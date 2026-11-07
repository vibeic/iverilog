`timescale 1ps/1ps
// Between two ordinary vector ports the only link is the vector port
// buffer, which carries every bit. A record that names one bit
// (s7.Z[5] r7.A[5] on [7:4] ports, s3.Z[1] r3.A[1] on [3:0] ports) must
// delay that bit only: the other bits of the link pass undelayed, also
// when they change in the same step and in the other direction (a
// one-bit delay placed on the whole link aborted or delayed them all).
// When every bit of a link is named (s2/r2), each gets its own delay,
// and annotating the file twice lands on the same paths. A vector
// output with two loads (s5 to r5a and r5b) gives each load its own
// delay.
module wide_link_source7(input [7:4] D, output [7:4] Z); assign Z = D; endmodule
module wide_link_receiver7(input [7:4] A, output [7:4] Y); assign Y = A; endmodule
module wide_link_source3(input [3:0] D, output [3:0] Z); assign Z = D; endmodule
module wide_link_receiver3(input [3:0] A, output [3:0] Y); assign Y = A; endmodule
module wide_link_source2(input [1:0] D, output [1:0] Z); assign Z = D; endmodule
module wide_link_receiver2(input [1:0] A, output [1:0] Y); assign Y = A; endmodule
module top;
  reg [7:4] D7 = 0;
  reg [3:0] D3 = 0;
  wire [7:4] Z7, Y7;
  wire [3:0] Z3, Y3;
  reg [1:0] D2 = 0;
  wire [1:0] Z2, Y2;
  reg [1:0] D5 = 0;
  wire [1:0] Z5, Y5a, Y5b;
  integer e74 = 0, e75 = 0, e30 = 0, e31 = 0, e20 = 0, e21 = 0;
  integer e5a0 = 0, e5b0 = 0, e5a1 = 0, e5b1 = 0;
  wide_link_source7 s7(D7, Z7);
  wide_link_receiver7 r7(Z7, Y7);
  wide_link_source3 s3(D3, Z3);
  wide_link_receiver3 r3(Z3, Y3);
  wide_link_source2 s2(D2, Z2);
  wide_link_receiver2 r2(Z2, Y2);
  wide_link_source2 s5(D5, Z5);
  wide_link_receiver2 r5a(Z5, Y5a);
  wide_link_receiver2 r5b(Z5, Y5b);
  initial begin
    $sdf_annotate("ivltests/interconnect_vector_wide_link.sdf", top);
    #50 $sdf_annotate("ivltests/interconnect_vector_wide_link.sdf", top);
    #50 D7 = 4'b0011; D3 = 4'b0011; D2 = 2'b11; D5 = 2'b11;
    #100 D7 = 4'b0010; D3 = 4'b0010; D2 = 2'b10; D5 = 2'b10;
    #100 D7 = 4'b0001; D3 = 4'b0001; D2 = 2'b01; D5 = 2'b01;
    #100;
    if (e74 != 3 || e75 != 2 || e30 != 3 || e31 != 2 || e20 != 3 || e21 != 2)
      $fatal(1, "FAIL events %0d %0d %0d %0d %0d %0d", e74, e75, e30, e31, e20, e21);
    if (e5a0 != 3 || e5b0 != 3 || e5a1 != 2 || e5b1 != 2)
      $fatal(1, "FAIL two-load events %0d %0d %0d %0d", e5a0, e5b0, e5a1, e5b1);
    if (Y7 !== 4'b0001 || Y3 !== 4'b0001 || Y2 !== 2'b01 || Y5a !== 2'b01 || Y5b !== 2'b01)
      $fatal(1, "FAIL final values %b %b %b %b %b", Y7, Y3, Y2, Y5a, Y5b);
    $display("PASSED");
    $finish(0);
  end
  // Named bits: delayed by the record.
  always @(Y7[5]) if ($time > 50) begin
    e75 = e75 + 1;
    if (!((e75 == 1 && Y7[5] === 1'b1 && $time == 103) ||
          (e75 == 2 && Y7[5] === 1'b0 && $time == 305)))
      $fatal(1, "FAIL named bit Y7[5]=%b event %0d at %0t", Y7[5], e75, $time);
  end
  always @(Y3[1]) if ($time > 50) begin
    e31 = e31 + 1;
    if (!((e31 == 1 && Y3[1] === 1'b1 && $time == 107) ||
          (e31 == 2 && Y3[1] === 1'b0 && $time == 309)))
      $fatal(1, "FAIL named bit Y3[1]=%b event %0d at %0t", Y3[1], e31, $time);
  end
  // Other bits of the same links: not delayed.
  always @(Y7[4]) if ($time > 50) begin
    e74 = e74 + 1;
    if ($time != 100 * e74 || Y7[4] !== e74[0])
      $fatal(1, "FAIL unnamed bit Y7[4]=%b event %0d at %0t", Y7[4], e74, $time);
  end
  always @(Y3[0]) if ($time > 50) begin
    e30 = e30 + 1;
    if ($time != 100 * e30 || Y3[0] !== e30[0])
      $fatal(1, "FAIL unnamed bit Y3[0]=%b event %0d at %0t", Y3[0], e30, $time);
  end
  // Both bits named: each with its own delay.
  always @(Y2[0]) if ($time > 50) begin
    e20 = e20 + 1;
    if (!((e20 == 1 && Y2[0] === 1'b1 && $time == 111) ||
          (e20 == 2 && Y2[0] === 1'b0 && $time == 212) ||
          (e20 == 3 && Y2[0] === 1'b1 && $time == 311)))
      $fatal(1, "FAIL named bit Y2[0]=%b event %0d at %0t", Y2[0], e20, $time);
  end
  always @(Y2[1]) if ($time > 50) begin
    e21 = e21 + 1;
    if (!((e21 == 1 && Y2[1] === 1'b1 && $time == 113) ||
          (e21 == 2 && Y2[1] === 1'b0 && $time == 317)))
      $fatal(1, "FAIL named bit Y2[1]=%b event %0d at %0t", Y2[1], e21, $time);
  end
  // Two loads of one vector output: each load has its own delay.
  always @(Y5a[0]) if ($time > 50) begin
    e5a0 = e5a0 + 1;
    if ($time != 100 * e5a0 + (e5a0 == 2 ? 21 : 19) || Y5a[0] !== e5a0[0])
      $fatal(1, "FAIL load a Y5a[0]=%b event %0d at %0t", Y5a[0], e5a0, $time);
  end
  always @(Y5b[0]) if ($time > 50) begin
    e5b0 = e5b0 + 1;
    if ($time != 100 * e5b0 + (e5b0 == 2 ? 25 : 23) || Y5b[0] !== e5b0[0])
      $fatal(1, "FAIL load b Y5b[0]=%b event %0d at %0t", Y5b[0], e5b0, $time);
  end
  always @(Y5a[1]) if ($time > 50) begin
    e5a1 = e5a1 + 1;
    if (!((e5a1 == 1 && $time == 100) || (e5a1 == 2 && $time == 300)))
      $fatal(1, "FAIL load a unnamed Y5a[1] event %0d at %0t", e5a1, $time);
  end
  always @(Y5b[1]) if ($time > 50) begin
    e5b1 = e5b1 + 1;
    if (!((e5b1 == 1 && $time == 100) || (e5b1 == 2 && $time == 300)))
      $fatal(1, "FAIL load b unnamed Y5b[1] event %0d at %0t", e5b1, $time);
  end
  always @(Y7[7:6] or Y3[3:2]) if ($time > 50)
    $fatal(1, "FAIL constant bits changed at %0t", $time);
endmodule
