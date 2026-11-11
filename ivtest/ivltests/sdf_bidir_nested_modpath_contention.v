`timescale 1ps/1ps
module contention_leaf(input x, oe_n, inout p, output sense);
  bufif0 driver(p, x, oe_n);
  assign sense = p;
  specify
    (x => p) = (0, 0);
    (oe_n => p) = (0, 0, 0, 0, 0, 0);
  endspecify
endmodule

module contention_cell(input x, oe_n, inout p, output sense);
  contention_leaf inner(x, oe_n, p, sense);
  specify
    (x => p) = (5, 5);
    (oe_n => p) = (5, 5, 5, 5, 5, 5);
  endspecify
endmodule

module top;
  reg x = 0, oe_n = 0;
  reg external_en = 0, external_x = 0;
  wire p, sense;
  bufif1 external_driver(p, external_x, external_en);
  contention_cell dut(x, oe_n, p, sense);
  task check(input logic expected);
    if (p !== expected || sense !== expected)
      $fatal(1, "t=%0t p=%b sense=%b expected=%b", $time, p, sense, expected);
  endtask
  initial begin
    #100 x = 1;
    #1 external_en = 1;
    #2 check(1'b0);
    #3 check(1'bx);
    #1 external_en = 0;
    #1 check(1'b1);
    #12 oe_n = 1;
    #3 begin external_x = 1; external_en = 1; end
    #3 check(1'b1);
    #1 external_x = 0;
    #1 check(1'b0);
    #1 external_en = 0;
    #1 check(1'bz);
    $display("PASS pending-drive contention");
    $finish;
  end
endmodule
