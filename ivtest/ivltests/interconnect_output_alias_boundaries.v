`include "ivltests/interconnect_output_alias_check.vh"

module ab_source(input wire D, output wire Z);
  assign Z = D;
  specify
    (D => Z) = (0, 0);
  endspecify
endmodule

module ab_relay(input wire I, output wire O);
  assign O = I;
  specify
    (I => O) = (0, 0);
  endspecify
endmodule

module ab_wrapper(
  input wire D,
  output wire [1:0] T, H, G
);
  wire a, b;
  ab_source s(D, a);
  ab_relay relay_u(a, b);

  assign T[0] = a;
  assign T[1] = a;
  assign H[0] = b;
  assign H[1] = 1'b0;
  buf #1 gate0(G[0], a);
  assign G[1] = 1'b1;
endmodule

module top;
  wire D;
  wire [1:0] T, H, G;
  alias_scalar_stim stimulus(D);
  ab_wrapper dut(D, T, H, G);

  initial begin
    if ($test$plusargs("bad"))
      $sdf_annotate("ivltests/interconnect_output_alias_boundaries_bad.sdf", dut);
    $sdf_annotate("ivltests/interconnect_output_alias_boundaries.sdf", dut);
  end

  alias_event_check #(0, 5) src(dut.a);
  alias_event_check #(0, 7) t0(T[0]);
  alias_event_check #(0, 9) t1(T[1]);

  alias_event_check #(0, 7) relay_input(dut.relay_u.I);
  alias_event_check #(0, 10) relay_output(dut.b);
  alias_event_check #(0, 13) h0(H[0]);

  alias_event_check #(0, 6, 1) g0(G[0]);
  alias_stable_check #(0) hg(H[1]);
  alias_stable_check #(1) gg(G[1]);

  initial begin
    #180;
    $display("PASSED");
    $finish(0);
  end
endmodule
