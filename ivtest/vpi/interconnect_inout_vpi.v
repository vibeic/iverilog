// With -ginterconnect an inout port that the design drives from one side
// only gets a directed buffer. VPI (e.g. cocotb) can still write the net on
// either side of it. A deposit, force or release must then act on the whole
// connection, exactly as on the single net without -ginterconnect: the gold
// file is the output without -ginterconnect.
module rd(inout p, output y);
  assign y = p;
endmodule

module src(inout p, input a, input oe);
  assign p = oe ? a : 1'bz;
endmodule

module rd4(inout [3:0] p, output [3:0] y);
  assign y = p;
endmodule

module mid(inout p, output y);
  rd leaf(.p(p), .y(y));
endmodule

module top(inout io, input i, output o, output o2);
  wire w, w2, w3, y3;
  wire [3:0] bus, by;

  rd r1(.p(io), .y());      // root inout, read inside
  rd r2(.p(i), .y());       // root input into an inout
  rd r3(.p(o), .y());       // root output only read through an inout
  rd r4(.p(w), .y());       // undriven wire
  src s5(.p(w2), .a(1'b0), .oe(1'b1)); // driven inside s5 ...
  rd r5(.p(w2), .y(o2));    // ... and read inside r5
  mid m6(.p(w3), .y(y3));   // two inout ports in a row
  rd4 v7(.p(bus), .y(by));  // a vector, written bit by bit

  initial begin
    $monitor("%0t io=%v r1=%v i=%v r2=%v o=%v r3=%v w=%v r4=%v w2=%v r5=%v s5=%v w3=%v m6=%v leaf=%v y3=%v bus=%b v7=%b by=%b",
             $time, io, r1.p, i, r2.p, o, r3.p, w, r4.p, w2, r5.p, s5.p,
             w3, m6.p, m6.leaf.p, y3, bus, v7.p, by);
    #1 $put("top.io", "1", 0);
    #1 $put("top.i", "0", 0);
    #1 $put("top.o", "1", 0);
    #1 $put("top.w", "1", 0);
    #1 $put("top.r4.p", "0", 0);
    #1 $put("top.w2", "1", 1);
    #1 $put("top.w2", "1", 2);
    #1 $put("top.r5.p", "1", 1);
    #1 $put("top.r5.p", "1", 2);
    #1 $put("top.s5.p", "1", 1);
    #1 $put("top.s5.p", "1", 2);
    #1 $put("top.r1.p", "0", 1);
    #1 $put("top.r1.p", "0", 2);
    #1 $put("top.w3", "1", 1);
    #1 $put("top.w3", "1", 2);
    #1 $put("top.m6.leaf.p", "0", 1);
    #1 $put("top.m6.p", "1", 0);
    #1 $put("top.m6.leaf.p", "0", 2);
    #1 $putbit("top.bus", 1, "1", 0);
    #1 $putbit("top.v7.p", 2, "0", 0);
    #1 $put("top.bus", "0101", 1);
    #1 $putbit("top.v7.p", 3, "1", 0);
    #1 $put("top.bus", "0101", 2);
    #1 $finish(0);
  end
endmodule
