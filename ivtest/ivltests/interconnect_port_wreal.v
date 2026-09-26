// -ginterconnect puts a buffer on every module port. A wreal port has no
// drive strength, so the net the buffer drives must stay a real net (vvp has
// no strength-aware real net). The gold file is the output without
// -ginterconnect.
module tb;
  real val;
  wreal w_in, w_out;

  assign w_in = val;
  scale u (.a(w_in), .y(w_out));

  initial begin
    val = 1.25;
    #1 $display("%0t: in=%0.3f out=%0.3f", $time, w_in, w_out);
    val = -0.5;
    #1 $display("%0t: in=%0.3f out=%0.3f", $time, w_in, w_out);
    $finish(0);
  end
endmodule

module scale(input wreal a, output wreal y);
  assign y = a * 4.0;
endmodule
