`ifndef ALIAS_CHECK_VH
`define ALIAS_CHECK_VH
`timescale 1ns/1ps

// Normal stimulus:
// 10+OFFSET: 0, 40+OFFSET: 1, 70+OFFSET: Z,
// 100+OFFSET: X, 130+OFFSET: 0.
//
// GATE=1 expects Z->X conversion and therefore only four events.
module alias_event_check #(
  parameter integer OFFSET = 0,
  parameter integer LATENCY = 0,
  parameter integer GATE = 0
)(input wire q);
  integer count = 0;
  integer step;
  integer total;
  realtime wanted_time;
  reg wanted_value;
  reg armed = 0;

  initial begin
    #1;
    if (q !== 1'bx)
      $fatal(1, "%m: baseline %b, expected X", q);
    armed = 1;
    #169;
    total = GATE ? 4 : 5;
    if (count != total)
      $fatal(1, "%m: count %0d, expected %0d", count, total);
    if (q !== 1'b0)
      $fatal(1, "%m: final value %b, expected 0", q);
  end

  always @(q) if (armed) begin
    total = GATE ? 4 : 5;
    if (count >= total)
      $fatal(1, "%m: extra event at %0.3f: %b", $realtime, q);

    begin
      step = (GATE && count == 3) ? 4 : count;
      wanted_time = 10 + 30*step + OFFSET + LATENCY;
      case (step)
        0: wanted_value = 1'b0;
        1: wanted_value = 1'b1;
        2: wanted_value = GATE ? 1'bx : 1'bz;
        3: wanted_value = 1'bx;
        4: wanted_value = 1'b0;
        default: $fatal(1, "%m: invalid oracle step");
      endcase
    end

    if ($realtime != wanted_time || q !== wanted_value)
      $fatal(1,
        "%m: event %0d at %0.3f=%b; expected %0.3f=%b",
        count, $realtime, q, wanted_time, wanted_value);
    count = count + 1;
  end
endmodule

module alias_stable_check #(
  parameter VALUE = 1'b0
)(input wire q);
  reg armed = 0;
  initial begin
    #1;
    if (q !== VALUE)
      $fatal(1, "%m: baseline %b, expected %b", q, VALUE);
    armed = 1;
  end
  always @(q) if (armed)
    $fatal(1, "%m: unexpected event at %0.3f: %b", $realtime, q);
endmodule

module alias_scalar_stim(output reg D = 1'bx);
  initial begin
    #10 D = 1'b0;
    #30 D = 1'b1;
    #30 D = 1'bz;
    #30 D = 1'bx;
    #30 D = 1'b0;
  end
endmodule

module alias_vector_stim(output reg [3:0] D = 4'bxxxx);
  integer phase, bitno;
  reg value;
  initial begin
    #10;
    for (phase = 0; phase < 5; phase = phase + 1) begin
      case (phase)
        0: value = 1'b0;
        1: value = 1'b1;
        2: value = 1'bz;
        3: value = 1'bx;
        4: value = 1'b0;
      endcase
      for (bitno = 0; bitno < 4; bitno = bitno + 1) begin
        D[bitno] = value;
        #1;
      end
      #26;
    end
  end
endmodule
`endif
