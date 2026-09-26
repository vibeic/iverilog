// Port coercion must see an inout port connection under -ginterconnect as
// the direct connection it stands for: an input port driven from inside
// through a pad's inout terminal, and an output port that only feeds a
// pad's inout terminal, are coerced to inout exactly as without
// -ginterconnect, and the values on both sides are the same (the gold
// file is the output without -ginterconnect).
`timescale 1ns/1ps

module tb;
  reg a, rx;
  wire i_net, o_net;

  assign o_net = rx;

  drv_child u_drv (.a(a), .i(i_net));
  rcv_child u_rcv (.o(o_net));

  initial begin
    a = 1'b0; rx = 1'b1;
    #1 $display("%0t: i=%v/%v o=%v/%v y=%b", $time, i_net, u_drv.i, o_net, u_rcv.o, u_rcv.y);
    a = 1'b1; rx = 1'b0;
    #1 $display("%0t: i=%v/%v o=%v/%v y=%b", $time, i_net, u_drv.i, o_net, u_rcv.o, u_rcv.y);
    $finish(0);
  end
endmodule

// The input port i is driven from inside by the pad.
module drv_child(input wire a, input wire i);
  outpad u_pad (.A(a), .PAD(i));
endmodule

// The output port o is only read inside, through the pad.
module rcv_child(output wire o);
  wire y;
  inpad u_pad (.PAD(o), .Y(y));
endmodule

module outpad(input wire A, inout wire PAD);
  bufif1 (PAD, A, 1'b1);
endmodule

module inpad(inout wire PAD, output wire Y);
  buf (Y, PAD);
endmodule
