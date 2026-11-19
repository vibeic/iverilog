// A wildcard (INSTANCE *) WIDTH/PERIOD record must annotate every
// instance of the celltype below the annotation scope, and nothing else.
`timescale 1ps/1ps
module wtchk_leaf(input wire CLK);
  reg notifier = 0;
  specify
    $width(posedge CLK, 10, 0, notifier);
    $period(posedge CLK, 10, notifier);
  endspecify
endmodule
`timescale 1ps/1ps
module wtchk_other(input wire CLK);
  reg notifier = 0;
  specify
    $width(posedge CLK, 10, 0, notifier);
    $period(posedge CLK, 10, notifier);
  endspecify
endmodule
`timescale 1ps/1ps
module wtchk_wrap(input wire CLK);
  wtchk_leaf inner(CLK);
endmodule
`timescale 1ps/1ps
module tb;
  reg CLK = 0;
  wtchk_leaf a(CLK), b(CLK);
  wtchk_wrap w(CLK);
  wtchk_other o(CLK);
  initial begin
    $sdf_annotate("ivltests/sdf_wildcard_tchk.sdf", tb);
    $period_limit("tb.a", "width", "CLK", "posedge", 20.0, 20);
    $period_limit("tb.b", "width", "CLK", "posedge", 20.0, 20);
    $period_limit("tb.w.inner", "width", "CLK", "posedge", 20.0, 20);
    $period_limit("tb.o", "width", "CLK", "posedge", 10.0, 10);
    $period_limit("tb.a", "period", "CLK", "posedge", 30.0, 30);
    $period_limit("tb.b", "period", "CLK", "posedge", 30.0, 30);
    $period_limit("tb.w.inner", "period", "CLK", "posedge", 30.0, 30);
    $period_limit("tb.o", "period", "CLK", "posedge", 10.0, 10);
    $display("PASSED");
    $finish;
  end
endmodule
