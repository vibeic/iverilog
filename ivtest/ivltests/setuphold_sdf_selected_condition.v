`timescale 1ps/1ps
module timed_input(input clk, enable, input [2:0] d, output reg q);
    reg notifier = 0;
    wire delayed_clk;
    wire [2:0] delayed_d;
    always @(posedge delayed_clk) q <= delayed_d[2];
    specify
        specparam nominal_setup = 4, nominal_hold = 2;
        $setuphold(posedge clk, posedge d[2], nominal_setup, nominal_hold,
                   notifier, enable==1'b1, enable==1'b1, delayed_clk, delayed_d[2]);
    endspecify
endmodule

module tb;
    reg clk = 0, enable = 1;
    reg [2:0] d = 0;
    wire q;
    timed_input dut(clk, enable, d, q);
    initial begin
        $sdf_annotate("ivltests/setuphold_sdf_selected_condition.sdf", tb);
        #94 d[2] = 1;
        #6 clk = 1;
        #25;
        if (q !== 0 || dut.notifier !== 0 || dut.delayed_d[2] !== 1)
            $fatal(1, "wrong selected-bit delayed data or notifier");
        clk = 0; d[2] = 0;
        #86 d[2] = 1;
        #14 clk = 1;
        #25;
        if (dut.notifier !== 1)
            $fatal(1, "missing selected-bit signed violation");
        clk = 0; d[2] = 0; enable = 0;
        #86 d[2] = 1;
        #14 clk = 1;
        #25;
        if (dut.notifier !== 1)
            $fatal(1, "disabled selected-bit check toggled notifier");
        $display("PASSED");
        $finish;
    end
endmodule
