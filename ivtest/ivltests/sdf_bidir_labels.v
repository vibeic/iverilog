`timescale 1ps/1ps
module label_pad(input A, OE, inout PAD);
  bufif1(PAD, A, OE);
endmodule

module label_chip #(parameter LEFT=0, RIGHT=1)
  (input [1:0] A, input OE, inout [LEFT:RIGHT] bus);
  label_pad pad0(A[1], OE, bus[LEFT]);
  label_pad pad1(A[0], OE, bus[RIGHT]);
endmodule

module top;
  reg [1:0] a=2'b10, external_value=2'b01;
  reg oe=1, external_enable=0;
  wire [1:0] bus0, bus1, bus2, bus3;
  assign bus0=external_enable ? external_value : 2'bzz;
  assign bus1=external_enable ? external_value : 2'bzz;
  assign bus2=external_enable ? external_value : 2'bzz;
  assign bus3=external_enable ? external_value : 2'bzz;
  label_chip #(0,1) dut0(a,oe,bus0);
  label_chip #(3,4) dut1(a,oe,bus1);
  label_chip #(4,3) dut2(a,oe,bus2);
  label_chip #(1,0) dut3(a,oe,bus3);
  initial begin
`ifdef BADWIRE
    $sdf_annotate("ivltests/sdf_bidir_labels_wrong.sdf",top);
`else
    $sdf_annotate("ivltests/sdf_bidir_labels.sdf",top);
    $sdf_annotate("ivltests/sdf_bidir_labels.sdf",top);
`endif
    #1;
    if ({bus0,bus1,bus2,bus3} !== {4{2'b10}})
      $fatal(1,"FAIL pad drive");
    external_enable=1;
    #1;
    if ({bus0,bus1,bus2,bus3} !== {4{2'bxx}})
      $fatal(1,"FAIL contention");
    oe=0;
    #1;
    if ({bus0,bus1,bus2,bus3} !== {4{2'b01}})
      $fatal(1,"FAIL external drive");
    external_enable=0;
    #1;
    if ({bus0,bus1,bus2,bus3} !== {4{2'bzz}})
      $fatal(1,"FAIL high impedance");
    $display("PASSED");
    $finish(0);
  end
endmodule
