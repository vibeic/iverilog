// A wildcard (INSTANCE *) timing check record must annotate every
// instance of the celltype below the annotation scope, and nothing else.
`timescale 1ps/1ps
module wtchk_leaf(input wire CLK, D);
  reg notifier = 0;
  reg setup_notifier = 0;
  specify
    $width(posedge CLK, 10, 0, notifier);
    $period(posedge CLK, 10, notifier);
    $setup(D, posedge CLK, 10, setup_notifier);
  endspecify
endmodule
`timescale 1ps/1ps
module wtchk_other(input wire CLK, D);
  reg notifier = 0;
  reg setup_notifier = 0;
  specify
    $width(posedge CLK, 10, 0, notifier);
    $period(posedge CLK, 10, notifier);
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
    $sdf_annotate("ivltests/sdf_wildcard_tchk.sdf", tb);
    $period_limit("tb.a", "width", "CLK", "posedge", 20.0, 20);
    $period_limit("tb.b", "width", "CLK", "posedge", 20.0, 20);
    $period_limit("tb.w.inner", "width", "CLK", "posedge", 20.0, 20);
    $period_limit("tb.o", "width", "CLK", "posedge", 10.0, 10);
    $period_limit("tb.a", "period", "CLK", "posedge", 30.0, 30);
    $period_limit("tb.b", "period", "CLK", "posedge", 30.0, 30);
    $period_limit("tb.w.inner", "period", "CLK", "posedge", 30.0, 30);
    $period_limit("tb.o", "period", "CLK", "posedge", 10.0, 10);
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
