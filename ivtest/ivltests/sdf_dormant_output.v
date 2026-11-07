`timescale 1ps/1ps
module dormant_pad(input OUT, OE_N, output PAD);
  specify
    (OUT => PAD) = (0, 0);
    (OE_N => PAD) = (0, 0);
  endspecify
endmodule
module top;
  reg value = 0, enable = 0;
  wire pad;
  dormant_pad dut(value, enable, pad);
  initial begin
    $sdf_annotate("ivltests/sdf_dormant_output.sdf", dut);
    #20;
    if (pad !== 1'bz) $fatal(1, "FAIL undriven output");
    value = 1;
    enable = 1;
    #20;
    if (pad !== 1'bz) $fatal(1, "FAIL inactive path changed output");
    $display("PASSED"); $finish(0);
  end
endmodule
