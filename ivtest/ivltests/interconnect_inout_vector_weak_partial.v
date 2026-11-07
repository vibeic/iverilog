`timescale 1ps/1ps
module pad(input A, inout PAD);
  buf (weak0, weak1) (PAD, A);
endmodule
module chip(input A, output [3:0] Z);
  pad u(A, Z[2]);
endmodule
module top;
  reg A=0;
  wire [3:0] Z;
  chip dut(A,Z);
  initial begin
    $sdf_annotate("ivltests/interconnect_inout_vector_weak_partial.sdf",dut);
    #100 A=1;
    #10;
    $display("Z=%b strength=%v",Z,Z[2]);
    if(Z[2] !== 1'b1 || $sformatf("%v",Z[2]) != "We1") $fatal(1,"wrong projected strength");
    $display("PASSED");
    $finish;
  end
endmodule
