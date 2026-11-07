`timescale 1ns/1ns
module initial_x_source(input A, output [3:0] Z);
  assign Z = {4{A}};
endmodule
module initial_x_receiver(inout PAD, output Y);
  buf (Y, PAD);
endmodule
module top;
  reg A;
  wire [3:0] Z;
  wire Y;
  initial_x_source s(A, Z);
  initial_x_receiver r(Z[2], Y);
  initial begin
    #1;
    if (Y !== 1'bx || $sformatf("%v", r.PAD) != "StX")
      $fatal(1, "FAIL first strong X did not propagate");
    A = 0;
    #1;
    if (Y !== 1'b0) $fatal(1, "FAIL zero after initial X");
    A = 1'bx;
    #1;
    if (Y !== 1'bx || $sformatf("%v", r.PAD) != "StX")
      $fatal(1, "FAIL later strong X did not propagate");
    $display("PASSED");
    $finish;
  end
endmodule
