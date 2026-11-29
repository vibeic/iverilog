`timescale 1ps/1ps
module tb;
    reg clk = 0, d = 0, r = 0, enabled = 1;
    reg setup_notifier = 0, removal_notifier = 0;
    wire delayed_clk, delayed_d, delayed_removal_clk, delayed_reset;
    reg q;
    always @(posedge delayed_clk) q <= delayed_d;

    specify
        // Negative setup shifts the clock. Negative removal shifts the
        // reset relative to its use at the (also shared) clock edge.
        $setuphold(posedge clk, posedge d, -12, 24,
                   setup_notifier, enabled, enabled, delayed_clk, delayed_d);
        $recrem(posedge r, posedge clk, 24, -8,
                removal_notifier, enabled, enabled, delayed_reset, delayed_removal_clk);
    endspecify

    initial begin
        #100 clk = 1;
        #5 d = 1;
        #40;
        if (q !== 1 || setup_notifier !== 0)
            $fatal(1, "data before the signed setup endpoint was not captured");

        clk = 0; d = 0;
        #100 clk = 1;
        #16 d = 1;
        #30;
        if (setup_notifier !== 1)
            $fatal(1, "missing signed setup violation");

        clk = 0;
        #100 r = 1;
        #16 clk = 1;
        #40;
        if (removal_notifier !== 1)
            $fatal(1, "missing signed removal violation");

        clk = 0; d = 0; r = 0; enabled = 0;
        #100 r = 1;
        #16 clk = 1;
        #16 d = 1;
        #40;
        if (setup_notifier !== 1 || removal_notifier !== 1)
            $fatal(1, "disabled signed check toggled its notifier");
        $display("PASSED");
        $finish;
    end
endmodule
