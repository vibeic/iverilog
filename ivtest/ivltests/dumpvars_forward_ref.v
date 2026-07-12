// Check that an argument of $dumpvars may name a signal that is
// declared textually after the task call. Statement-order elaboration
// must still bind the identifier against the completed module scope
// (v11 semantics). See vibeic/vibe-ic#125.

module dumpvars_forward_ref;

   initial begin
      $dumpfile("work/dumpvars_forward_ref.vcd");
      $dumpvars(1, later_wire);
      $dumpvars(0, later_reg);
      #1 $display("PASSED");
      $finish(0);
   end

   wire later_wire = 1'b0;
   reg  later_reg  = 1'b1;

endmodule
