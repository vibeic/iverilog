module top;
  reg value;
  wire select_one = 1'b1;
  wire [1:0] result;
  assign result[1] = select_one ? value : 1'b0;
  initial begin
    #1;
    if (result !== 2'bxz) $fatal(1, "initial partial update %b", result);
    value = 0;
    #1;
    if (result !== 2'b0z) $fatal(1, "zero partial update %b", result);
    value = 1;
    #1;
    if (result !== 2'b1z) $fatal(1, "one partial update %b", result);
    force result[1] = 1'b0;
    value = 0;
    #1;
    value = 1;
    #1;
    if (result !== 2'b0z) $fatal(1, "forced partial update %b", result);
    release result[1];
    #1;
    if (result !== 2'b1z) $fatal(1, "released partial update %b", result);
    value = 1'bz;
    #1;
    if (result !== 2'bzz) $fatal(1, "high impedance partial update %b", result);
    $display("PASSED");
    $finish(0);
  end
endmodule
