`timescale 1ps/1ps
// A record that names no bit (s.Z r.A between two [3:0] or [1:0]
// ports) delays the whole link. With one delay every bit moves at the
// source edge plus that delay, also when the bits change in different
// directions in one step (su, sm). With rise/fall delays the bits here
// move together, so each update arrives after its edge delay (sr, s2).
module whole_vector_source4(input [3:0] D, output [3:0] Z); assign Z = D; endmodule
module whole_vector_receiver4(input [3:0] A, output [3:0] Y); assign Y = A; endmodule
module whole_vector_source2(input [1:0] D, output [1:0] Z); assign Z = D; endmodule
module whole_vector_receiver2(input [1:0] A, output [1:0] Y); assign Y = A; endmodule
module top;
  reg [3:0] Du = 0, Dm = 0, Dr = 0;
  reg [1:0] D2 = 0;
  wire [3:0] Zu, Yu, Zm, Ym, Zr, Yr;
  wire [1:0] Z2, Y2;
  integer eu = 0, em = 0, er = 0, e2 = 0;
  whole_vector_source4 su(Du, Zu);
  whole_vector_receiver4 ru(Zu, Yu);
  whole_vector_source4 sm(Dm, Zm);
  whole_vector_receiver4 rm(Zm, Ym);
  whole_vector_source4 sr(Dr, Zr);
  whole_vector_receiver4 rr(Zr, Yr);
  whole_vector_source2 s2(D2, Z2);
  whole_vector_receiver2 r2(Z2, Y2);
  initial begin
    $sdf_annotate("ivltests/interconnect_whole_vector_port.sdf", top);
    #100 Du = 4'b1111; Dm = 4'b1010; Dr = 4'b1111; D2 = 2'b11;
    #100 Du = 4'b0000; Dm = 4'b0101; Dr = 4'b0000; D2 = 2'b00;
    #100 Du = 4'b1111; Dm = 4'b1100; Dr = 4'b1111;
    #100 Du = 4'b0000; Dm = 4'b0000; Dr = 4'b0000;
    #100;
    if (eu != 4 || em != 4 || er != 4 || e2 != 2)
      $fatal(1, "FAIL events %0d %0d %0d %0d", eu, em, er, e2);
    if (Yu !== 4'b0000 || Ym !== 4'b0000 || Yr !== 4'b0000 || Y2 !== 2'b00)
      $fatal(1, "FAIL final values %b %b %b %b", Yu, Ym, Yr, Y2);
    $display("PASSED");
    $finish(0);
  end
  always @(Yu) if ($time > 0) begin
    eu = eu + 1;
    if ($time != 100 * eu + 7 || Yu !== (eu[0] ? 4'b1111 : 4'b0000))
      $fatal(1, "FAIL su/ru Yu=%b event %0d at %0t", Yu, eu, $time);
  end
  always @(Ym) if ($time > 0) begin
    em = em + 1;
    if (!((em == 1 && Ym === 4'b1010 && $time == 107) ||
          (em == 2 && Ym === 4'b0101 && $time == 207) ||
          (em == 3 && Ym === 4'b1100 && $time == 307) ||
          (em == 4 && Ym === 4'b0000 && $time == 407)))
      $fatal(1, "FAIL sm/rm Ym=%b event %0d at %0t", Ym, em, $time);
  end
  always @(Yr) if ($time > 0) begin
    er = er + 1;
    if ($time != 100 * er + (er[0] ? 3 : 5) || Yr !== (er[0] ? 4'b1111 : 4'b0000))
      $fatal(1, "FAIL sr/rr Yr=%b event %0d at %0t", Yr, er, $time);
  end
  always @(Y2) if ($time > 0) begin
    e2 = e2 + 1;
    if (!((e2 == 1 && Y2 === 2'b11 && $time == 103) ||
          (e2 == 2 && Y2 === 2'b00 && $time == 205)))
      $fatal(1, "FAIL s2/r2 Y2=%b event %0d at %0t", Y2, e2, $time);
  end
endmodule
