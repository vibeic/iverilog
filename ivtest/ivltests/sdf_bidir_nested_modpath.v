`timescale 1ps/1ps
module probe_inner(input OUT, OE_N, input [2:0] DM, input SLOW,
                   inout PAD, ALT, output IN);
  bufif0 driver(PAD, OUT, OE_N);
`ifdef EXPLICIT_TRAN
  tran esd(PAD, ALT);
`endif
  assign IN = PAD;
  specify
    if (OE_N==1'b0 & DM[2]==1'b1 & DM[1]==1'b1 & DM[0]==1'b0 & SLOW==1'b0)
      (OUT => PAD) = (0, 0);
    if (DM[2]==1'b1 & DM[1]==1'b1 & DM[0]==1'b0 & SLOW==1'b0)
      (OE_N => PAD) = (0, 0, 0, 0, 0, 0);
  endspecify
endmodule

module probe_cell(input OUT, OE_N, input [2:0] DM, input SLOW,
                  inout PAD, ALT, output IN);
  probe_inner inner(.OUT(OUT), .OE_N(OE_N), .DM(DM), .SLOW(SLOW),
                    .PAD(PAD), .ALT(ALT), .IN(IN));
  specify
    if (OE_N==1'b0 & DM[2]==1'b1 & DM[1]==1'b1 & DM[0]==1'b0 & SLOW==1'b0)
      (OUT => PAD) = (0, 0);
    if (DM[2]==1'b1 & DM[1]==1'b1 & DM[0]==1'b0 & SLOW==1'b0)
      (OE_N => PAD) = (0, 0, 0, 0, 0, 0);
  endspecify
endmodule

module top;
  reg OUT = 0, OE_N = 0, SLOW = 0;
  reg [2:0] DM = 3'b110;
  reg external_enable = 0, external_value = 0;
  wire PAD, ALT, IN;
  integer events = 0;
  integer output_errors = 0;
  integer input_errors = 0;

  // Keep the outside driver connected, even during outbound timing checks.
  assign PAD = external_enable ? external_value : 1'bz;
  probe_cell dut(.OUT(OUT), .OE_N(OE_N), .DM(DM), .SLOW(SLOW),
                 .PAD(PAD), .ALT(ALT), .IN(IN));

  task check_output(input expected_value, input time expected_time);
    if (PAD !== expected_value || $time != expected_time) begin
      $display("FAIL outbound event=%0d expected=%0t:%b observed=%0t:%b",
               events, expected_time, expected_value, $time, PAD);
      output_errors = output_errors + 1;
    end
  endtask

  task check_input(input expected_value);
    if (PAD !== expected_value || IN !== expected_value) begin
      $display("FAIL inbound time=%0t expected=%b PAD=%b IN=%b",
               $time, expected_value, PAD, IN);
      input_errors = input_errors + 1;
    end
  endtask

  always @(PAD) if ($time > 50 && $time < 450) begin
    events = events + 1;
    $display("PAD event %0d time=%0t value=%b", events, $time, PAD);
    case (events)
      1: check_output(1'b1, 103);
      2: check_output(1'b0, 205);
      3: check_output(1'bz, 307);
      4: check_output(1'b0, 407);
      default: begin
        $display("FAIL extra outbound event time=%0t", $time);
        output_errors = output_errors + 1;
      end
    endcase
  end

  initial begin
    $sdf_annotate("ivltests/sdf_bidir_nested_modpath.sdf", top);
    #100 OUT = 1;
    #100 OUT = 0;
    #100 OE_N = 1;
    #100 OE_N = 0;
    #100;
    if (events != 4) begin
      $display("FAIL outbound event count expected=4 observed=%0d", events);
      output_errors = output_errors + 1;
    end
    if (output_errors == 0) $display("PASS outbound events=4");
    // Turn off the inner driver before checking the return path through IN.
    OE_N = 1;
    #100 external_value = 1;
    external_enable = 1;
    #20 check_input(1'b1);
    external_value = 0;
    #20 check_input(1'b0);
    external_enable = 0;
    #20 check_input(1'bz);
    if (input_errors == 0) $display("PASS inbound checks=3");
    if (output_errors || input_errors)
      $fatal(1, "waveform errors outbound=%0d inbound=%0d", output_errors, input_errors);
    $display("PASSED");
    $finish(0);
  end
endmodule
