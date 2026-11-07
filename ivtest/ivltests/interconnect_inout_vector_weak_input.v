`timescale 1ps/1ps
module source(input A, output [3:0] Z);
  assign (weak0, weak1) Z = {4{A}};
endmodule
module receiver(inout PAD, output Y);
  buf(Y,PAD);
endmodule
module top;
  reg A=0;
  wire [3:0] Z;
  wire Y;
  source s(A,Z);
  receiver r(Z[2],Y);
  initial begin
    $sdf_annotate("ivltests/interconnect_inout_vector_weak_input.sdf",top);
    #100 A=1;
    #10;
    $display("Z=%v PAD=%v Y=%v",Z[2],r.PAD,Y);
    if(Y !== 1'b1 || $sformatf("%v",r.PAD) != "We1") $fatal(1,"wrong projected input strength");
    $display("PASSED");
    $finish;
  end
endmodule
