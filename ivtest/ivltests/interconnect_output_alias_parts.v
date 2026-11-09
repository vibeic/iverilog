`include "ivltests/interconnect_output_alias_check.vh"

module ap_source(input wire [3:0] D, output wire [5:2] Z);
  assign Z = D;
endmodule

module ap_wrapper(
  input wire [3:0] D,
  output wire [10:7] P
);
  wire [5:2] a;
  ap_source v(D, a);

`ifdef WIDE_PART
  assign P[9:8] = a[4:3];
`else
  assign P[8:8] = a[3:3];
  assign P[9:9] = a[4:4];
`endif

  assign P[10] = 1'b0;
  assign P[7] = 1'b1;
endmodule

module top;
  wire [3:0] D;
  wire [10:7] P;
  alias_vector_stim stimulus(D);
  ap_wrapper dut(D, P);

  initial $sdf_annotate("ivltests/interconnect_output_alias_parts.sdf", dut);

  alias_event_check #(1, 10) p0(P[8]);
  alias_event_check #(2, 11) p1(P[9]);
  alias_stable_check #(0) pg0(P[10]);
  alias_stable_check #(1) pg1(P[7]);

  initial begin
    #180;
    $display("PASSED");
    $finish(0);
  end
endmodule
