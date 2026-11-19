// A wildcard (INSTANCE *) timing check record must annotate every
// instance of the celltype below the annotation scope, and nothing else.
`timescale 1ps/1ps
module wtchk_leaf(input wire CLK, D);
  reg setup_notifier = 0;
  specify
    $setup(D, posedge CLK, 10, setup_notifier);
  endspecify
endmodule
`timescale 1ps/1ps
module wtchk_other(input wire CLK, D);
  reg setup_notifier = 0;
  specify
    $setup(D, posedge CLK, 10, setup_notifier);
  endspecify
endmodule
`timescale 1ps/1ps
module wtchk_wrap(input wire CLK, D);
  wtchk_leaf inner(CLK, D);
endmodule
`timescale 1ps/1ps
module tb;
  reg CLK = 0, D = 0;
  wtchk_leaf a(CLK, D), b(CLK, D);
  wtchk_wrap w(CLK, D);
  wtchk_other o(CLK, D);
  initial begin
    #1;
    $sdf_annotate("ivltests/sdf_wildcard_two_event.sdf", tb);
    $sh_watch("tb.a", "setup", "CLK", "posedge", "D", "any", 40.0, 40, "setup_notifier", 1'b0, 0);
    $sh_watch("tb.b", "setup", "CLK", "posedge", "D", "any", 40.0, 40, "setup_notifier", 1'b0, 0);
    $sh_watch("tb.w.inner", "setup", "CLK", "posedge", "D", "any", 40.0, 40, "setup_notifier", 1'b0, 0);
    $sh_watch("tb.o", "setup", "CLK", "posedge", "D", "any", 10.0, 10, "setup_notifier", 1'b0, 0);
    $sh_start;
    #1;
    $sh_finish;
    $finish;
  end
endmodule
