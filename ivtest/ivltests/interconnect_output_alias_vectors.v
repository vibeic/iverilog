`include "ivltests/interconnect_output_alias_check.vh"

module av_source(input wire [3:0] D, output wire [5:2] Z);
  assign Z = D;
endmodule

module av_wrapper(
  input wire [3:0] D,
  output wire [7:4] Y,
  output wire [1:4] A
);
  wire [5:2] a;
  av_source v(D, a);
  assign Y[7:4] = a[5:2];
  assign A[1:4] = a[5:2];
endmodule

module top;
  wire [3:0] D;
  wire [7:4] Y;
  wire [1:4] A;
  alias_vector_stim stimulus(D);
  av_wrapper dut(D, Y, A);

  initial $sdf_annotate("ivltests/interconnect_output_alias_vectors.sdf", dut);

  alias_event_check #(0, 2) y0(Y[4]);
  alias_event_check #(1, 3) y1(Y[5]);
  alias_event_check #(2, 4) y2(Y[6]);
  alias_event_check #(3, 5) y3(Y[7]);

  alias_event_check #(0, 6) a0(A[4]);
  alias_event_check #(1, 7) a1(A[3]);
  alias_event_check #(2, 8) a2(A[2]);
  alias_event_check #(3, 9) a3(A[1]);

  initial begin
    #180;
    $display("PASSED");
    $finish(0);
  end
endmodule
