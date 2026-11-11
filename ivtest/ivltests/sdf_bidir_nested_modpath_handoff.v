`timescale 1ps/1ps
module handoff_leaf(input en, inout p);
  bufif1 driver(p, 1'b1, en);
  specify
    (en => p) = (5, 5);
  endspecify
endmodule

module handoff_cell(input en, inout p);
  handoff_leaf inner(en, p);
  specify
    (en => p) = (0, 0);
  endspecify
endmodule

module top;
  reg en = 0, external_en = 1;
  wire p;
  integer negedges = 0;
  bufif1 #(0, 0, 15) external_driver(p, 1'b1, external_en);
  handoff_cell dut(en, p);
  always @(negedge p) if ($time > 20) begin
    negedges = negedges + 1;
    $display("HANDOFF negedge at %0t", $time);
  end
  initial begin
    #20;
    if (p !== 1'b1) $fatal(1, "External drive not established");
    #70 external_en = 0;
    #10 en = 1;
    #20;
    if (p !== 1'b1 || negedges != 0)
      $fatal(1, "Unexpected handoff: p=%b negedges=%0d", p, negedges);
    $display("PASS simultaneous handoff");
    $finish;
  end
endmodule
