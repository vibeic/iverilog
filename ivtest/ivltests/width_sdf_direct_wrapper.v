`timescale 1ps/1ps
module pulse(input clock);
    reg notifier = 0;
    specify
        $width(posedge clock, 3, 0, notifier);
    endspecify
endmodule

module wrapper(input clk, other);
    pulse target(clk);
    pulse unrelated(other);
endmodule

module tb;
    reg clk = 0, other = 0;
    wrapper dut(clk, other);
    initial begin
        $sdf_annotate("ivltests/width_sdf_direct_wrapper.sdf", tb);
        #100 clk = 1; other = 1;
        #5 clk = 0; other = 0;
        #10;
        if (dut.target.notifier !== 1 || dut.unrelated.notifier !== 0)
            $fatal(1, "WIDTH did not bind only to the forwarded scalar input");
        $display("PASSED");
        $finish;
    end
endmodule
