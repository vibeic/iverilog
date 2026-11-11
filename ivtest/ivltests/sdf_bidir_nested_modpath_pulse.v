`timescale 1ps/1ps
module pulse_leaf(input a, y, inout p);
  bufif1 local_driver(p, a, y);
  specify
    (a => p) = (0, 0);
  endspecify
endmodule

module pulse_cell(input a, y, inout p);
  pulse_leaf inner(a, y, p);
  specify
    (y => p) = (0, 5);
  endspecify
endmodule

module top;
  reg a = 0, y = 0;
  reg external_en = 0;
  wire p;
  bufif1 external_driver(p, 1'b0, external_en);
  integer pulse_rises = 0;
  pulse_cell dut(a, y, p);
  always @(posedge p) if ($time > 90) begin
    pulse_rises = pulse_rises + 1;
    $display("PULSE posedge at %0t", $time);
  end
  initial begin
    #20 y = 1;
    #70;
    if (p !== 1'b0) $fatal(1, "Initial drive did not settle: p=%b", p);
    #10 begin a = 1; a = 0; end
    #20;
    if (p !== 1'b0 || pulse_rises != 0)
      $fatal(1, "Unexpected same-slot pulse: p=%b rises=%0d", p, pulse_rises);
    #10 external_en = 1;
    #2;
    if (p !== 1'b0) $fatal(1, "External hold mismatch");
    $display("PASS mixed-delay same-slot pulse rejection");
    $finish;
  end
endmodule
