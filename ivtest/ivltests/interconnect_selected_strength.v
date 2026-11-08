`timescale 1ps/1ps
// Unnamed bits retain their strength both when input arrives and when a
// named bit is delivered. Compare with an unannotated load of the same
// source, including strength-only changes and chained selected-bit paths.
module selected_strength_source(input [3:0] D, input weak_en, pull_en,
                                output [3:0] Z);
  assign (weak0, weak1) Z = weak_en ? D : 4'bz;
  assign (pull0, pull1) Z = pull_en ? D : 4'bz;
endmodule
module selected_strength_receiver(input [3:0] A); endmodule
module top;
  reg [3:0] D = 0;
  reg weak_en = 1, pull_en = 0;
  wire [3:0] Z;
  selected_strength_source s(D, weak_en, pull_en, Z);
  selected_strength_receiver r(Z), chain(Z), reference(Z);

  task check_strength;
    integer b;
    begin
      for (b = 0; b < 4; b = b + 1) begin
        if (b != 2 && $sformatf("%v", r.A[b]) !=
                      $sformatf("%v", reference.A[b]))
          $fatal(1, "unnamed bit %0d at %0t: %v, reference %v",
                 b, $time, r.A[b], reference.A[b]);
        if (b != 1 && b != 2 && $sformatf("%v", chain.A[b]) !=
                                $sformatf("%v", reference.A[b]))
          $fatal(1, "chained unnamed bit %0d at %0t: %v, reference %v",
                 b, $time, chain.A[b], reference.A[b]);
      end
    end
  endtask

  task drive(input [3:0] value, input weak_drive, pull_drive);
    reg old_bit, old_chain_bit;
    begin
      old_bit = r.A[2];
      old_chain_bit = chain.A[1];
      D = value;
      weak_en = weak_drive;
      pull_en = pull_drive;
      #1;
      check_strength;
      if (r.A[2] !== old_bit || chain.A[2] !== old_bit ||
          chain.A[1] !== old_chain_bit)
        $fatal(1, "named bit changed before its delay at %0t", $time);
      #7;
      check_strength;
      if (r.A[2] !== value[2] || chain.A[2] !== value[2])
        $fatal(1, "named bit not delivered at %0t", $time);
      #4;
      check_strength;
      if (chain.A[1] !== value[1])
        $fatal(1, "chained named bit not delivered at %0t", $time);
      #88;
    end
  endtask

  initial begin
    #10 $sdf_annotate("ivltests/interconnect_selected_strength.sdf", top);
    #90;
    drive(4'b0101, 1, 0);
    drive(4'b1010, 1, 0);
    drive(4'b0x0x, 1, 0);
    drive(4'bzzzz, 1, 0);
    drive(4'b0000, 1, 0);
    drive(4'b0000, 0, 1);
    drive(4'b0000, 1, 0);
    drive(4'b1111, 0, 1);
    drive(4'bxxxx, 0, 1);
    drive(4'bzzzz, 0, 1);
    $display("PASSED");
    $finish(0);
  end
endmodule
