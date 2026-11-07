`timescale 1ns/1ps
module vector_pad(input A, OE, inout PAD);
  bufif1 (weak0, weak1) (PAD, A, OE);
endmodule
module vector_receiver(inout PAD, output Y);
  buf (Y, PAD);
endmodule
module vector_pad_chip(input [3:0] A, OE, inout [7:4] PAD);
  for (genvar i=0; i<4; i=i+1) begin:g
    vector_pad u(A[i], OE[i], PAD[i+4]);
  end
endmodule
module top;
  reg [3:0] a=4'b1010, oe=4'b1111, external_value=4'b0101;
  reg external_enable=0;
  wire [7:4] pad;
  wire [3:0] single_direction;
  wire [3:0] received;
  for (genvar i=0; i<4; i=i+1) begin:receive
    vector_receiver u(single_direction[i], received[i]);
  end
  assign pad = external_enable ? external_value : 4'bzzzz;
  vector_pad_chip dut(a, oe, pad);
  for (genvar i=0; i<4; i=i+1) begin:weak_only
    vector_pad u(a[i], oe[i], single_direction[i]);
  end
  initial begin
    #1;
    if (pad !== 4'b1010 || single_direction !== 4'b1010) $fatal(1,"FAIL internal drive");
    if ($sformatf("%v",single_direction[0]) != "We0") $fatal(1,"FAIL weak0 %v",single_direction[0]);
    if ($sformatf("%v",single_direction[1]) != "We1") $fatal(1,"FAIL weak1 %v",single_direction[1]);
    if ($sformatf("%v",receive[0].u.PAD) != "We0") $fatal(1,"FAIL input projection %v",receive[0].u.PAD);
    if (received !== 4'b1010) $fatal(1,"FAIL receive value");
    external_enable=1;
    #1;
    if (pad !== 4'b0101 || single_direction !== 4'b1010) $fatal(1,"FAIL strong external drive");
    oe=0;
    #1;
    if (pad !== 4'b0101 || single_direction !== 4'bzzzz) $fatal(1,"FAIL disabled internal drive");
    external_enable=0;
    #1;
    if (pad !== 4'bzzzz) $fatal(1,"FAIL high impedance");
    $display("PASSED");
    $finish(0);
  end
endmodule
