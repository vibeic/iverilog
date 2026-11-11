`timescale 1ps/1ps
module ancestor_switch_leaf(input a, leaf_en, inout PAD, output sense);
  bufif1 driver(PAD, a, leaf_en);
  assign sense = PAD;
  specify
    (a => PAD) = (0, 0);
  endspecify
endmodule

module ancestor_switch_cell(input a, leaf_en, side_en, inout p, output sense);
  wire side;
  ancestor_switch_leaf inner(a, leaf_en, p, sense);
  bufif1 side_driver(side, a, side_en);
  specify
    (a => p) = (0, 0);
  endspecify
endmodule

module top;
  reg a = 0, leaf_en = 0, side_en = 1;
  reg external_enable = 0, external_value = 0;
  wire p, sense;
  integer outbound_events = 0, inbound_events = 0, releases = 0;

  ancestor_switch_cell dut(a, leaf_en, side_en, p, sense);
  // The ancestor owns this switch, whose endpoints are both inside dut.
  tran ancestor_link(dut.inner.PAD, dut.side);
  assign p = external_enable ? external_value : 1'bz;

  always @(p) if ($time > 50) begin
    case ($time)
      100: begin
        if (p !== 1'b1) $fatal(1, "Immediate rise value=%b", p);
        outbound_events = outbound_events + 1;
      end
      200: begin
        if (p !== 1'b0) $fatal(1, "Immediate fall value=%b", p);
        outbound_events = outbound_events + 1;
      end
      300: begin
        if (p !== 1'bz) $fatal(1, "Disabled side driver value=%b", p);
        releases = releases + 1;
      end
      400: begin
        if (p !== 1'b1) $fatal(1, "Inbound high value=%b", p);
        inbound_events = inbound_events + 1;
      end
      420: begin
        if (p !== 1'b0) $fatal(1, "Inbound low value=%b", p);
        inbound_events = inbound_events + 1;
      end
      440: begin
        if (p !== 1'bz) $fatal(1, "Inbound Z value=%b", p);
        inbound_events = inbound_events + 1;
      end
      default: $fatal(1, "Unexpected pad event at %0t value=%b", $time, p);
    endcase
  end

  task check(input expected);
    if (p !== expected || sense !== expected)
      $fatal(1, "Readback at %0t expected=%b p=%b sense=%b",
             $time, expected, p, sense);
  endtask

  initial begin
    $sdf_annotate("ivltests/sdf_bidir_nested_modpath_ancestor_switch.sdf", top);
    #50 check(1'b0);
    #50 a = 1;
    #1 check(1'b1);
    #99 a = 0;
    #1 check(1'b0);
    #49;
    if (outbound_events != 2)
      $fatal(1, "Outbound events=%0d expected=2", outbound_events);
    #50 side_en = 0;
    #1 check(1'bz);
    #99;
    external_value = 1;
    external_enable = 1;
    #1 check(1'b1);
    #19 external_value = 0;
    #1 check(1'b0);
    #19 external_enable = 0;
    #1 check(1'bz);
    #19;
    if (inbound_events != 3 || releases != 1)
      $fatal(1, "Inbound events=%0d releases=%0d", inbound_events, releases);
    $display("PASS ancestor switch outbound=2 inbound=3");
    $finish(0);
  end
endmodule
