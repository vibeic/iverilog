`include "ivltests/interconnect_output_alias_check.vh"

module af_source(input wire D, output wire Z);
  assign Z = D;
endmodule

module af_wrapper(
  input wire D,
  output wire [2:0] R,
  output wire [1:0] B
);
  wire s;
  af_source u(D, s);
  assign R[0] = s;
  assign R[1] = s;
  assign R[2] = 1'b0;
  assign B[0] = s;
  assign B[1] = 1'b1;
endmodule

module top;
  wire D;
  wire [2:0] R;
  wire [1:0] B;
  alias_scalar_stim stimulus(D);
  af_wrapper dut(D, R, B);

  initial begin
    if ($test$plusargs("single"))
      $sdf_annotate("ivltests/interconnect_output_alias_fanout_single.sdf", dut);
    else if ($test$plusargs("reverse"))
      $sdf_annotate("ivltests/interconnect_output_alias_fanout_reverse.sdf", dut);
    else
      $sdf_annotate("ivltests/interconnect_output_alias_fanout.sdf", dut);
  end

  alias_event_check #(0, 2) r0(R[0]);

  // Both alternatives monitor from the baseline. No event is sampled away.
  generate
    if (1) begin : checks
      integer n1 = 0, nb = 0;
      integer latency1, latencyb;
      integer step1, stepb;
      reg armed = 0;
      reg expected1, expectedb;

      initial begin
        latency1 = $test$plusargs("single") ? 0 : 5;
        latencyb = $test$plusargs("single") ? 0 : 8;
        #1;
        if (R[1] !== 1'bx || B[0] !== 1'bx)
          $fatal(1, "fanout baseline");
        armed = 1;
        #169;
        if (n1 != 5 || nb != 5 || R[1] !== 0 || B[0] !== 0)
          $fatal(1, "fanout final counts %0d %0d", n1, nb);
      end

      always @(R[1]) if (armed) begin
        if (n1 >= 5) $fatal(1, "extra R[1] event");
        case (n1)
          0,4: expected1 = 0;
          1: expected1 = 1;
          2: expected1 = 1'bz;
          3: expected1 = 1'bx;
        endcase
        if ($realtime != 10 + 30*n1 + latency1 ||
            R[1] !== expected1)
          $fatal(1, "R[1] event %0d at %0.3f=%b",
                 n1, $realtime, R[1]);
        n1 = n1 + 1;
      end

      always @(B[0]) if (armed) begin
        if (nb >= 5) $fatal(1, "extra B[0] event");
        case (nb)
          0,4: expectedb = 0;
          1: expectedb = 1;
          2: expectedb = 1'bz;
          3: expectedb = 1'bx;
        endcase
        if ($realtime != 10 + 30*nb + latencyb ||
            B[0] !== expectedb)
          $fatal(1, "B[0] event %0d at %0.3f=%b",
                 nb, $realtime, B[0]);
        nb = nb + 1;
      end
    end
  endgenerate

  alias_stable_check #(0) rg(R[2]);
  alias_stable_check #(1) bg(B[1]);

  initial begin
    #180;
    $display("PASSED");
    $finish(0);
  end
endmodule
