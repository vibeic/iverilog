`include "ivltests/interconnect_output_alias_check.vh"

// A gate-level parent that instantiates a gate-level child. The delay
// calculator names the two cell pins of each wire, whatever levels of
// hierarchy lie between them.
module th_cell(input wire A, output wire X);
  assign X = A;
  specify
    (A => X) = (0, 0);
  endspecify
endmodule

module th_child(
  input wire clk,
  input wire [1:0] d,
  output wire q,
  output wire [1:0] o
);
  wire n0, n1, n2;
  th_cell in0(clk, n0);
  th_cell in1(clk, n1);
  th_cell in2(d[1], n2);
  th_cell out0(n0, q);
  th_cell out1(n1, o[0]);
  th_cell out2(n2, o[1]);
endmodule

module th_parent(
  input wire clk,
  input wire [1:0] d,
  output wire q,
  output wire [1:0] o,
  output wire r
);
  th_child mprj(.clk(clk), .d({d[1], d[0]}), .q(q), .o({o[1], o[0]}));
  th_cell top0(q, r);
endmodule

module top;
  wire D;
  wire q, r;
  wire [1:0] o;
  alias_scalar_stim stimulus(D);
  th_parent dut(D, {D, 1'b0}, q, o, r);

  initial begin
    if ($test$plusargs("through"))
      $sdf_annotate("ivltests/interconnect_through_hierarchy_bad.sdf", dut);
    $sdf_annotate("ivltests/interconnect_through_hierarchy.sdf", dut);
  end

  // Two loads of one parent port inside the child keep their own delays.
  alias_event_check #(0, 2) in0(dut.mprj.in0.A);
  alias_event_check #(0, 3) in1(dut.mprj.in1.A);
  // A bit of a parent vector port to a cell inside the child.
  alias_event_check #(0, 4) in2(dut.mprj.in2.A);
  // A cell inside the child to a parent port and to a parent cell.
  alias_event_check #(0, 7) q0(q);
  alias_event_check #(0, 8) top0(dut.top0.A);
  alias_event_check #(0, 9) r0(r);
  // Cells inside the child to bits of a parent vector port.
  alias_event_check #(0, 10) o0(o[0]);
  alias_event_check #(0, 12) o1(o[1]);

  initial begin
    #180;
    $display("PASSED");
    $finish(0);
  end
endmodule
