// Selected vector bits obey the scalar INTERCONNECT pulse contract:
// canceled transactions cannot publish a later request at an obsolete deadline.
`timescale 1ps/1ps
module selected_pulse_source(input drive, output Q);
  assign (weak0, weak1) Q = drive;
endmodule
module selected_pulse_wrapper(input drive, output Q);
  selected_pulse_source s(drive, Q);
endmodule
module selected_pulse_load(input [1:0] A); endmodule
module selected_pulse_destination(input [1:0] I);
  selected_pulse_load target(I), second(I), raw(I);
endmodule
module selected_pulse_reference(input I); endmodule
module top;
  reg drive;
  wire n, scalar_n;
  selected_pulse_wrapper source(drive, n);
  selected_pulse_destination dest({n, n});
  selected_pulse_source scalar_source(drive, scalar_n);
  selected_pulse_reference reference(scalar_n);
  integer first_count = 0, second_count = 0, reference_count = 0;

  task check;
    input integer index;
    input value;
    time wanted;
    reg expected;
    begin
      case (index)
        0: begin wanted=13500; expected=1; end
        1: begin wanted=35000; expected=0; end
        2: begin wanted=63500; expected=1'bz; end
        3: begin wanted=82000; expected=1; end
        4: begin wanted=105000; expected=1'bx; end
        5: begin wanted=125000; expected=1'bz; end
        6: begin wanted=145000; expected=0; end
        7: begin wanted=163500; expected=1; end
        8: begin wanted=185000; expected=0; end
        9: begin wanted=202000; expected=1; end
       10: begin wanted=207000; expected=0; end
       11: begin wanted=243500; expected=1; end
       12: begin wanted=275000; expected=0; end
       default: $fatal(1, "extra selected/scalar event at %0t: %b", $time, value);
      endcase
      if ($time != wanted || value !== expected)
        $fatal(1, "overlap event %0d at %0t/%b, expected %0t/%b",
               index, $time, value, wanted, expected);
    end
  endtask

  always @(dest.target.A[0]) if ($time > 9000) begin
    check(first_count, dest.target.A[0]);
    first_count = first_count + 1;
  end
  // Selecting bit1 must not update or delay bit0 of this load.
  always @(dest.second.A[1]) if ($time > 9000) begin
    check(second_count, dest.second.A[1]);
    second_count = second_count + 1;
  end
  // The native scalar path independently satisfies the same explicit oracle.
  always @(reference.I) if ($time > 9000) begin
    check(reference_count, reference.I);
    reference_count = reference_count + 1;
  end
  time source_time;
  reg [23:0] vector_strength;
  task drive_to;
    input value;
    begin
      source_time = $time;
      // The ordinary concat feeding dest.I converts to normal drive strength.
      case (value)
        1'b0: vector_strength = "St0";
        1'b1: vector_strength = "St1";
        1'bx: vector_strength = "StX";
        1'bz: vector_strength = "HiZ";
      endcase
      drive = value;
    end
  endtask
  // Check each connection when that connection updates. Comparing all of
  // them in the source callback would observe intermediate delta propagation.
  always @(n) if ($time > 9000)
    if ($time != source_time || n !== drive)
      $fatal(1, "source delayed at %0t", $time);
  always @(dest.raw.A) if ($time > 9000)
    if ($time != source_time || dest.raw.A !== {drive, drive})
      $fatal(1, "raw fanout delayed at %0t", $time);
  always @(dest.target.A[1]) if ($time > 9000) begin
    if ($time != source_time || dest.target.A[1] !== drive ||
        $sformatf("%v", dest.target.A[1]) != $sformatf("%s", vector_strength))
      $fatal(1, "first unnamed bit time/value/strength at %0t", $time);
  end
  always @(dest.second.A[0]) if ($time > 9000) begin
    if ($time != source_time || dest.second.A[0] !== drive ||
        $sformatf("%v", dest.second.A[0]) != $sformatf("%s", vector_strength))
      $fatal(1, "second unnamed bit time/value/strength at %0t", $time);
  end

  initial begin
    $sdf_annotate("ivltests/interconnect_selected_pulse_overlap.sdf", top);
    drive_to(0);
    #9000;
    if (dest.target.A !== 0 || dest.second.A !== 0 || reference.I !== 0)
      $fatal(1, "selected/scalar initial values did not settle");
    #1000 drive_to(1); #1000 drive_to(0); #500 drive_to(1);
    #18500 drive_to(0);
    #20000;
    $sdf_annotate("ivltests/interconnect_selected_pulse_overlap.sdf", top);
    #10000 drive_to(1'bx); #1000 drive_to(0); #500 drive_to(1'bz);
    #18500 drive_to(1);
    #20000 drive_to(1'bx); #20000 drive_to(1'bz); #20000 drive_to(0);
    #20000 drive_to(1'bx); #1000 drive_to(0); #500 drive_to(1);
    #18500 drive_to(0);
    #20000 drive_to(1); #2000 drive_to(0); // equality survives at202000/207000
    #18000 drive_to(1); #0 drive_to(0);   // same-slot pulse is rejected
    #20000 drive_to(1); #1000 drive_to(0); #500 drive_to(1);
    #8500 drive_to(0); #1000 drive_to(1); // reject the short negative pulse
    #19000 drive_to(0);
    #30000;
    if (first_count != 13 || second_count != 13 || reference_count != 13 ||
        dest.target.A !== 0 || dest.second.A !== 0 || n !== 0)
      $fatal(1, "selected/scalar histories %0d/%0d/%0d", first_count,
             second_count, reference_count);
    $display("PASSED");
    $finish(0);
  end
endmodule
