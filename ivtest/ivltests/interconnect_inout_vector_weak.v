`timescale 1ps/1ps
module pad_vector_cell(input A, inout PAD);
  buf (weak0, weak1) (PAD, A);
endmodule
module pad_vector_chip(input A, output [3:0] Z);
  pad_vector_cell u2(A, Z[1]);
  pad_vector_cell u5(A, Z[0]);
  pad_vector_cell u7(A, Z[3]);
  pad_vector_cell u9(A, Z[2]);
endmodule
module top;
  reg A = 0;
  wire [3:0] Z;
  pad_vector_chip dut(A, Z);
  initial begin
    $sdf_annotate("ivltests/interconnect_inout_vector.sdf", dut);
    #50 $sdf_annotate("ivltests/interconnect_inout_vector.sdf", dut);
    #50 A = 1;
    #100 A = 0;
    #100;
    $display("PASSED");
    $finish;
  end
  initial begin
    #150;
    $display("SDF projected strength=%v", Z[0]);
    if ($sformatf("%v", Z[0]) != "We1") $fatal(1,"transparent SDF projection changed weak1");
  end
  genvar bit_index;
  for (bit_index = 0; bit_index < 4; bit_index = bit_index + 1) begin: check_bit
    integer events = 0;
    localparam RISE = bit_index == 0 ? 7 : bit_index == 1 ? 3 : bit_index == 2 ? 13 : 11;
    localparam FALL = bit_index == 0 ? 9 : bit_index == 1 ? 5 : bit_index == 2 ? 17 : 12;
    always @(Z[bit_index]) if ($time > 50) begin
      events = events + 1;
      if (events == 1 && (Z[bit_index] !== 1'b1 || $time != 100 + RISE))
        $fatal(1, "FAIL rise bit %0d at %0t", bit_index, $time);
      if (events == 2 && (Z[bit_index] !== 1'b0 || $time != 200 + FALL))
        $fatal(1, "FAIL fall bit %0d at %0t", bit_index, $time);
      if (events > 2) $fatal(1, "FAIL extra event bit %0d", bit_index);
    end
    final if (events != 2) $fatal(1, "FAIL bit %0d observed %0d", bit_index, events);
  end
endmodule
