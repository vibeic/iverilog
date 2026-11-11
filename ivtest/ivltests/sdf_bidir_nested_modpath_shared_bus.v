`timescale 1ps/1ps
module shared_bus_leaf(input OUT, OE_N, analog_on, inout PAD, BUS, output IN);
  bufif0 driver(PAD, OUT, OE_N);
  tranif1 analog_switch(PAD, BUS, analog_on);
  assign IN = PAD;
  specify
    (OUT => PAD) = (0, 0);
  endspecify
endmodule

module shared_bus_cell(input OUT, OE_N, analog_on, inout PAD, BUS, output IN);
  shared_bus_leaf inner(OUT, OE_N, analog_on, PAD, BUS, IN);
  specify
    (OUT => PAD) = (0, 0);
  endspecify
endmodule

module top;
  reg a0 = 0, a1 = 0, oe_n = 0, analog_on = 0;
  reg external_enable = 0, external_value = 0;
  wire p0, p1, in0, in1, bus;
  integer outbound_events = 0, ingress_events = 0;
  integer outbound0 = 0, outbound1 = 0;
  integer ingress0 = 0, ingress1 = 0;
  integer releases0 = 0, releases1 = 0;

  // Both pathless BUS ports alias the same root net.
  shared_bus_cell dut0(a0, oe_n, analog_on, p0, bus, in0);
  shared_bus_cell dut1(a1, oe_n, analog_on, p1, bus, in1);
  assign p0 = external_enable ? external_value : 1'bz;

  task check_event(input integer pad, input value);
    if ($time > 50) begin
      if ($time < 450) begin
        case (pad)
          0: begin
            outbound0 = outbound0 + 1;
            case (outbound0)
              1: if ($time != 103 || value !== 1'b1)
                   $fatal(1, "PAD0 rise at %0t value=%b", $time, value);
              2: if ($time != 305 || value !== 1'b0)
                   $fatal(1, "PAD0 fall at %0t value=%b", $time, value);
              default: $fatal(1, "Extra PAD0 outbound event");
            endcase
          end
          1: begin
            outbound1 = outbound1 + 1;
            case (outbound1)
              1: if ($time != 207 || value !== 1'b1)
                   $fatal(1, "PAD1 rise at %0t value=%b", $time, value);
              2: if ($time != 409 || value !== 1'b0)
                   $fatal(1, "PAD1 fall at %0t value=%b", $time, value);
              default: $fatal(1, "Extra PAD1 outbound event");
            endcase
          end
        endcase
        outbound_events = outbound_events + 1;
      end else if ($time >= 500 && $time <= 520) begin
        if (value !== 1'bz) $fatal(1, "Release PAD%0d value=%b", pad, value);
        if (pad == 0) releases0 = releases0 + 1;
        else releases1 = releases1 + 1;
      end else begin
        case ($time)
          620: if (value !== 1'b1) $fatal(1, "Ingress high PAD%0d", pad);
          640: if (value !== 1'b0) $fatal(1, "Ingress low PAD%0d", pad);
          660: if (value !== 1'bz) $fatal(1, "Ingress Z PAD%0d", pad);
          default: $fatal(1, "Unexpected PAD%0d event at %0t", pad, $time);
        endcase
        if (pad == 0) ingress0 = ingress0 + 1;
        else ingress1 = ingress1 + 1;
        ingress_events = ingress_events + 1;
      end
    end
  endtask

  task check_inputs(input expected);
    if (p0 !== expected || p1 !== expected ||
        in0 !== expected || in1 !== expected)
      $fatal(1, "Ingress at %0t expected=%b PAD0=%b PAD1=%b IN0=%b IN1=%b",
             $time, expected, p0, p1, in0, in1);
  endtask

  always @(p0) check_event(0, p0);
  always @(p1) check_event(1, p1);

  initial begin
    $sdf_annotate("ivltests/sdf_bidir_nested_modpath_shared_bus.sdf", top);
    #50 check_inputs(1'b0);
    #50 a0 = 1;
    #100 a1 = 1;
    #100 a0 = 0;
    #100 a1 = 0;
    #50;
    if (outbound_events != 4 || outbound0 != 2 || outbound1 != 2)
      $fatal(1, "Outbound count=%0d PAD0=%0d PAD1=%0d",
             outbound_events, outbound0, outbound1);
    #50 oe_n = 1;
    #20;
    check_inputs(1'bz);
    if (releases0 != 1 || releases1 != 1)
      $fatal(1, "Release count PAD0=%0d PAD1=%0d", releases0, releases1);
    #80 analog_on = 1;
    #1 check_inputs(1'bz);
    #19;
    external_value = 1;
    external_enable = 1;
    #1 check_inputs(1'b1);
    #19 external_value = 0;
    #1 check_inputs(1'b0);
    #19 external_enable = 0;
    #1 check_inputs(1'bz);
    #19;
    if (ingress_events != 6 || ingress0 != 3 || ingress1 != 3)
      $fatal(1, "Ingress count=%0d PAD0=%0d PAD1=%0d",
             ingress_events, ingress0, ingress1);
    $display("PASS shared bus outbound=4 ingress=6");
    $finish(0);
  end
endmodule
