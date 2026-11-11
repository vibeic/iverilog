// Wildcard INTERCONNECT increments update every selected cell.
`timescale 1ns/1ns
module buf_cell(output y, input a);
  assign y = a;
  specify
    (a => y) = 1;
  endspecify
endmodule

module pair(output z, input a);
  wire w;
  buf_cell u1(w, a);
  buf_cell u2(z, w);
endmodule

module top(output z1, output z2, input a);
  pair p1(z1, a);
  pair p2(z2, a);
endmodule

module tb;
  reg  a;
  wire z1, z2;
  reg  pass;
  time te, t1, t2;

  top dut(z1, z2, a);

  always @(z1) t1 = $time - te;
  always @(z2) t2 = $time - te;

  initial begin
    pass = 1'b1;
    a    = 1'b0;
    #10;   // let the initial x->0 settle out

    $sdf_annotate("ivltests/sdf_wildcard_ic_increment.sdf", dut);
    te = $time; a = 1'b1; #30;

    if (t1 != 13) begin
      $display("FAILED: p1 delay %0d, expected 13", t1);
      pass = 1'b0;
    end
    if (t2 != 13) begin
      $display("FAILED: p2 delay %0d, expected 13", t2);
      pass = 1'b0;
    end

    $sdf_annotate("ivltests/sdf_wildcard_ic_reset.sdf", dut);
    te = $time; a = 1'b0; #30;
    if (t1 != 6 || t2 != 6) begin
      $display("FAILED: replacement delays %0d %0d, expected 6 6", t1, t2);
      pass = 1'b0;
    end

    if (pass) $display("PASSED");
    else      $display("FAILED");
  end
endmodule
