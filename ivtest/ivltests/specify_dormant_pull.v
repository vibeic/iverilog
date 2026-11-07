`timescale 1ns/1ps
module dormant(input A, output tri1 Y, output tri0 Z);
  specify
    (A => Y) = (0, 0);
    (A => Z) = (0, 0);
  endspecify
endmodule
module top;
  reg source = 0;
  wire free_one, free_zero, held_zero, held_one;
  wire strong_zero = 1'b0, strong_one = 1'b1;
  dormant free_pad(source, free_one, free_zero);
  dormant held_pad(source, held_zero, held_one);
  tran (held_zero, strong_zero);
  tran (held_one, strong_one);
  task check;
    begin
      if ($sformatf("%v", free_one) != "Pu1" ||
          $sformatf("%v", free_zero) != "Pu0")
        $fatal(1, "implicit pull strength %v %v", free_one, free_zero);
      if (held_zero !== 1'b0 || held_one !== 1'b1)
        $fatal(1, "strong drive must beat implicit pull %v %v", held_zero, held_one);
    end
  endtask
  initial begin
    #1;
    check;
    source = 1;
    #1;
    check;
    $display("PASSED");
    $finish(0);
  end
endmodule
