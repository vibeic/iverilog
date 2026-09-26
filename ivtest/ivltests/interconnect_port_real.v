// -ginterconnect puts a buffer on every module port. A real, shortreal or
// 2-state port has no drive strength, so the net the buffer drives must stay
// the kind of net it is without -ginterconnect (vvp has no strength-aware
// real net). The gold file is the output without -ginterconnect.
module tb;
  real r_in, r_out;
  shortreal s_in, s_out;
  bit [3:0] b_in, b_out;
  logic [3:0] l_in, l_out;

  real r_res;
  shortreal s_res;
  bit [3:0] b_res;
  wire [3:0] l_res;

  dut u (.r_i(r_in), .r_o(r_res), .s_i(s_in), .s_o(s_res),
         .b_i(b_in), .b_o(b_res), .l_i(l_in), .l_o(l_res));

  initial begin
    r_in = 1.5; s_in = 2.25; b_in = 4'd5; l_in = 4'b10xz;
    #1 $display("%0t: r=%0.3f s=%0.3f b=%b l=%b", $time, r_res, s_res, b_res, l_res);
    r_in = -3.75; s_in = 0.5; b_in = 4'd10; l_in = 4'b0110;
    #1 $display("%0t: r=%0.3f s=%0.3f b=%b l=%b", $time, r_res, s_res, b_res, l_res);
    $finish(0);
  end
endmodule

module dut(input real r_i, output real r_o,
           input shortreal s_i, output shortreal s_o,
           input bit [3:0] b_i, output bit [3:0] b_o,
           input wire logic [3:0] l_i, output wire logic [3:0] l_o);
  assign r_o = r_i * 2.0;
  assign s_o = s_i + 1.0;
  assign b_o = ~b_i;
  assign l_o = l_i;
endmodule
