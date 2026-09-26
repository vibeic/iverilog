// -ginterconnect gives an inout port a directed buffer only where the port
// is driven from one side. That must never change a value: drive strengths,
// high impedance, pulls, contention and wired-net resolution seen on both
// sides of every inout port here are those of the design compiled without
// -ginterconnect (the gold file is that output).
`timescale 1ns/1ps

module tb;
  reg a, oe, rx;
  wire p_weak, p_pull, p_bidir, p_wand, p_in;

  assign (weak0, weak1) p_in = rx;
  pulldown (p_bidir);

  top dut(.a(a), .oe(oe), .p_weak(p_weak), .p_pull(p_pull),
          .p_bidir(p_bidir), .p_wand(p_wand), .p_in(p_in));

  initial begin
    a = 1'b0; oe = 1'b1; rx = 1'bz;
    #1 show;
    a = 1'b1;
    #1 show;
    oe = 1'b0; rx = 1'b1;
    #1 show;
    oe = 1'bx; rx = 1'b0;
    #1 show;
    a = 1'b0; oe = 1'b1;
    #1 show;
    $finish(0);
  end

  task show;
    // Each column: testbench net / net outside the pad port / PAD inside.
    $display("%0t: a=%b oe=%b | weak %v/%v/%v | pull %v/%v/%v | bidir %v/%v/%v | wand %v/%v/%v | in %v/%v/%v",
             $time, a, oe,
             p_weak, dut.p_weak, dut.u_weak.PAD,
             p_pull, dut.p_pull, dut.u_pull.PAD,
             p_bidir, dut.p_bidir, dut.u_bidir.PAD,
             p_wand, dut.w, dut.u_wand.PAD,
             p_in, dut.p_in, dut.u_in.PAD);
  endtask
endmodule

module top(input wire a, input wire oe, output wire p_weak, output wire p_pull,
           inout wire p_bidir, output wire p_wand, inout wire p_in);
  wand w;
  assign w = 1'b1;
  assign p_wand = w;

  weakpad u_weak (.A(a), .OE(oe), .PAD(p_weak));   // inside drives only
  pullpad u_pull (.A(a), .OE(oe), .PAD(p_pull));   // inside drives only
  pullpad u_bidir (.A(a), .OE(oe), .PAD(p_bidir)); // driven from both sides
  pullpad u_wand (.A(a), .OE(oe), .PAD(w));        // outside is a wand net
  inpad u_in (.PAD(p_in));                         // outside drives only
endmodule

module weakpad(input wire A, input wire OE, inout wire PAD);
  bufif1 (weak0, weak1) (PAD, A, OE);
endmodule

module pullpad(input wire A, input wire OE, inout wire PAD);
  bufif1 (PAD, A, OE);
  pullup (PAD);
endmodule

module inpad(inout wire PAD);
endmodule
