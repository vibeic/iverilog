`timescale 1ns/1ps

module output_alias_source(input D, output Z);
  assign Z = D;
endmodule

module output_alias_constant(output Z);
  assign Z = 1'b0;
endmodule

module output_alias_wrapper(input [2:0] D, output [2:0] Y, C);
  wire a, b, c, ca, cb, cc;
  output_alias_source s0(D[0], a), s1(D[1], b), s2(D[2], c);
  output_alias_constant c0(ca), c1(cb), c2(cc);
  assign Y[0] = a;
  assign Y[1] = b;
  assign Y[2] = c;
  assign C[0] = ca;
  assign C[1] = cb;
  assign C[2] = cc;
endmodule

// Use picoseconds for exact integer event-time comparisons.
`timescale 1ps/1ps

module output_alias_exact_check(
  input wire [2:0] Y,
  input wire [2:0] C,
  input wire check_dynamic,
  input wire finish_checks
);
  integer count = 0;
  time wanted_time;
  reg [2:0] wanted_value;
  reg constants_armed = 0;

  initial begin
    // Settled baseline, not an assertion about startup propagation latency.
    #1000;
    if (C !== 3'b000)
      $fatal(1, "constant baseline: %b, expected 000", C);
    constants_armed = 1;
  end

  // No sampling interval: every subsequent C event is a failure.
  always @(C) begin
    if (constants_armed)
      $fatal(1, "constant output changed at %0t ps: %b", $time, C);
  end

  always @(Y) begin
    if (check_dynamic) begin
      case (count)
        0: begin wanted_time = 12000; wanted_value = 3'b001; end
        1: begin wanted_time = 13000; wanted_value = 3'b011; end
        2: begin wanted_time = 14000; wanted_value = 3'b111; end
        3: begin wanted_time = 21100; wanted_value = 3'b11x; end
        4: begin wanted_time = 22100; wanted_value = 3'b1zx; end
        5: begin wanted_time = 23100; wanted_value = 3'b0zx; end
        default:
          $fatal(1, "extra Y event %0d at %0t ps: %b",
                 count, $time, Y);
      endcase

      if ($time != wanted_time || Y !== wanted_value)
        $fatal(1,
          "Y event %0d at %0t ps=%b; expected %0t ps=%b",
          count, $time, Y, wanted_time, wanted_value);

      count = count + 1;
    end
  end

  always @(posedge finish_checks) begin
    if (count != 6)
      $fatal(1, "Y event count %0d, expected 6", count);
    if (Y !== 3'b0zx || C !== 3'b000)
      $fatal(1, "final outputs: Y=%b C=%b", Y, C);
  end
endmodule

`timescale 1ns/1ps

module top;
  reg [2:0] D = 0;
  wire [2:0] Y, C;
  reg check_dynamic = 0;
  reg finish_checks = 0;

  output_alias_wrapper dut(D, Y, C);
  output_alias_exact_check exact_checks(
    Y, C, check_dynamic, finish_checks
  );

  initial begin
    $sdf_annotate(
      "ivltests/interconnect_continuous_output_alias.sdf", dut
    );

    #10;
    if (Y !== 0 || C !== 0)
      $fatal(1, "initial outputs %b %b", Y, C);

    check_dynamic = 1;
    D = 7;

    #1;
    if (Y !== 0)
      $fatal(1, "output changed before its delay: %b", Y);
    #1.1;
    if (Y !== 1)
      $fatal(1, "bit zero delay: %b", Y);
    #1;
    if (Y !== 3)
      $fatal(1, "bit one delay: %b", Y);
    #1;
    if (Y !== 7)
      $fatal(1, "bit two delay: %b", Y);

    #5;
    D = 3'b0zx;

    #1;
    if (Y !== 7)
      $fatal(1, "fall changed before delay: %b", Y);
    #1.1;
    if (Y !== 3'b11x)
      $fatal(1, "X transition delay: %b", Y);
    #1;
    if (Y !== 3'b1zx)
      $fatal(1, "Z transition delay: %b", Y);
    #1;
    if (Y !== 3'b0zx || C !== 0)
      $fatal(1, "final outputs: %b %b", Y, C);

    finish_checks = 1;
    // Allow the count checker to execute before reporting success.
    #0.001;
    $display("PASSED");
    $finish(0);
  end
endmodule
