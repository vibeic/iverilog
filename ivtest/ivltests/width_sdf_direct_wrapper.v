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

module local_width(input clk);
    pulse child(clk);
    reg notifier = 0;
    specify
        $width(posedge clk, 3, 0, notifier);
    endspecify
endmodule

module ambiguous(input clk);
    pulse first(clk);
    pulse second(clk);
endmodule

module tb;
    reg clk = 0, other = 0;
    wrapper dut(clk, other);
    local_width local_match(clk);
    ambiguous ambiguous_match(clk);
    initial begin
        $sdf_annotate("ivltests/width_sdf_direct_wrapper.sdf", tb);
        #100 clk = 1; other = 1;
        #5 clk = 0; other = 0;
        #10;
        if (dut.target.notifier !== 1 || dut.unrelated.notifier !== 0)
            $fatal(1, "WIDTH did not bind only to the forwarded scalar input");
        if (local_match.notifier !== 1 || local_match.child.notifier !== 0)
            $fatal(1, "WIDTH did not prefer the local check");
        if (ambiguous_match.first.notifier !== 0 ||
            ambiguous_match.second.notifier !== 0)
            $fatal(1, "WIDTH bound an ambiguous child check");
        $display("PASSED");
        $finish;
    end
endmodule
