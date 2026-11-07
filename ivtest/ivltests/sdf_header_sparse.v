`timescale 1ps/1ps
module sparse_header_cell(input A, output Z);
  buf (Z, A);
  specify (A => Z) = (1,1); endspecify
endmodule
module top;
  reg A = 0;
  wire Z;
  integer events = 0;
  sparse_header_cell dut(A,Z);
  initial begin
    $sdf_annotate("ivltests/sdf_header_sparse.sdf", top);
    #100 A = 1;
    #100 A = 0;
    #100;
    if (events != 2) $fatal(1, "FAIL events %0d", events);
    $display("PASSED");
    $finish(0);
  end
  always @(Z) if ($time > 50) begin
    events = events + 1;
    if (events == 1 && (Z !== 1'b1 || $time != 103)) $fatal(1, "FAIL rise %0t", $time);
    if (events == 2 && (Z !== 1'b0 || $time != 205)) $fatal(1, "FAIL fall %0t", $time);
  end
endmodule
