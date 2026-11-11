`include "ivltests/interconnect_output_alias_check.vh"

// Selected vector destinations share ancestor buffers with other loads.
// Each delay belongs to that destination bit, never to the source ancestor.
module hv_source(input D, output Z);
  assign Z = D;
endmodule
module hv_source_wrap(input D, output Z);
  hv_source src(D, Z);
endmodule
module hv_load(input [1:0] A); endmodule
module hv_destination(input [1:0] I);
  hv_load a(I), b(I), raw(I);
endmodule
module top;
  wire D, n;
  alias_scalar_stim stimulus(D);
  hv_source_wrap s(D, n);
  hv_destination d({n, n});
  hv_load direct({n, n});
  initial begin
    $sdf_annotate("ivltests/interconnect_hierarchy_vector_fanout.sdf", top);
    #1;
    $sdf_annotate("ivltests/interconnect_hierarchy_vector_fanout.sdf", top);
    #179;
    $display("PASSED");
    $finish(0);
  end
  alias_event_check #(0, 0) source_pin(s.src.Z);
  alias_event_check #(0, 0) source_wire(n);
  alias_event_check #(0, 0) ancestor_input(d.I[0]);
  alias_event_check #(0, 0) raw0(d.raw.A[0]);
  alias_event_check #(0, 0) raw1(d.raw.A[1]);
  alias_event_check #(0, 2) a0(d.a.A[0]);
  alias_event_check #(0, 7) a1(d.a.A[1]);
  alias_event_check #(0, 5) b0(d.b.A[0]);
  alias_event_check #(0, 0) b1(d.b.A[1]);
  // The final driver here is a concat, with no destination ancestor buffer.
  alias_event_check #(0, 3) direct0(direct.A[0]);
  alias_event_check #(0, 0) direct1(direct.A[1]);
endmodule
