`timescale 1ps/1ps
module bidir_pad(input A, OE, inout PAD);
  bufif1(PAD,A,OE);
endmodule
module bidir_chip(input [1:0] A, input OE, inout [1:0] bus);
  bidir_pad pad0(A[0],OE,bus[0]);
  bidir_pad pad1(A[1],OE,bus[1]);
endmodule
module top;
  reg [1:0] a=2'b10, external_value=2'b01;
  reg oe=1, external_enable=0;
  wire [1:0] bus;
  assign bus=external_enable ? external_value : 2'bzz;
  bidir_chip dut(a,oe,bus);
  initial begin
`ifdef BADWIRE
    $sdf_annotate("ivltests/sdf_bidir_wrong_bit.sdf",dut);
`elsif NONZEROWIRE
    $sdf_annotate("ivltests/sdf_bidir_nonzero.sdf",dut);
`else
    $sdf_annotate("ivltests/sdf_bidir_zero.sdf",dut);
    $sdf_annotate("ivltests/sdf_bidir_zero.sdf",dut);
`endif
    #1;
    if(bus!==2'b10) $fatal(1,"FAIL pad drive");
    external_enable=1;
    #1;
    if(bus!==2'bxx) $fatal(1,"FAIL contention");
    oe=0;
    #1;
    if(bus!==2'b01) $fatal(1,"FAIL external drive");
    external_enable=0;
    #1;
    if(bus!==2'bzz) $fatal(1,"FAIL high impedance");
    $display("PASSED"); $finish(0);
  end
endmodule
