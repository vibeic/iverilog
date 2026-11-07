`timescale 1ps/1ps
// Two annotations of one interconnect, spelled once with a bare one-bit
// port and once with an explicit bit select, must reach the same path:
// the second record replaces the delays of the first.
`ifdef SINGLETON
`define ALIAS_RANGE [0:0]
`elsif LABEL
`define ALIAS_RANGE [3:3]
`else
`define ALIAS_RANGE
`endif

`ifdef REVERSE
`define ALIAS_FIRST "ivltests/interconnect_one_bit_alias_indexed_first.sdf"
`define ALIAS_SECOND "ivltests/interconnect_one_bit_alias_bare_second.sdf"
`elsif SOURCE
`define ALIAS_FIRST "ivltests/interconnect_one_bit_alias_bare_first.sdf"
`define ALIAS_SECOND "ivltests/interconnect_one_bit_alias_source_second.sdf"
`elsif DESTINATION
`define ALIAS_FIRST "ivltests/interconnect_one_bit_alias_destination_first.sdf"
`define ALIAS_SECOND "ivltests/interconnect_one_bit_alias_bare_second.sdf"
`elsif LABEL
`define ALIAS_FIRST "ivltests/interconnect_one_bit_alias_bare_first.sdf"
`define ALIAS_SECOND "ivltests/interconnect_one_bit_alias_label_second.sdf"
`else
`define ALIAS_FIRST "ivltests/interconnect_one_bit_alias_bare_first.sdf"
`define ALIAS_SECOND "ivltests/interconnect_one_bit_alias_indexed_second.sdf"
`endif

module alias_source(input A, output `ALIAS_RANGE Z);
  buf (Z, A);
endmodule
module alias_receiver(input `ALIAS_RANGE A, output Y);
  buf (Y, A);
endmodule
module top;
  reg A = 0;
  wire Z, Y;
  integer events = 0;
  alias_source s(A, Z);
  alias_receiver r(Z, Y);
  initial begin
    $sdf_annotate(`ALIAS_FIRST, top);
    $sdf_annotate(`ALIAS_SECOND, top);
    #100 A = 1;
    #100 A = 0;
    #100;
    if (events != 2) $fatal(1, "FAIL missing delayed events");
    $display("PASSED");
    $finish;
  end
  always @(Y) if ($time > 50) begin
    events = events + 1;
    if (events == 1 && (Y !== 1'b1 || $time != 107))
      $fatal(1, "FAIL rise must use replacement delay 7");
    if (events == 2 && (Y !== 1'b0 || $time != 209))
      $fatal(1, "FAIL fall must use replacement delay 9");
    if (events > 2) $fatal(1, "FAIL extra delayed event");
  end
endmodule
