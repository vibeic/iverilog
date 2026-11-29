// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ps/1ps
module signed_flop(input clk, d, output reg q);
    reg notifier = 0;
    wire delayed_clk, delayed_d;
    always @(posedge delayed_clk) q <= delayed_d;
    specify
        $setuphold(posedge clk, posedge d, 1, 1, notifier, , , delayed_clk, delayed_d);
        $setuphold(posedge clk, negedge d, 1, 1, notifier, , , delayed_clk, delayed_d);
    endspecify
endmodule

module tb;
    reg clk = 0, d = 0;
    wire q_hold_first, q_setup_first, q_unannotated;
    signed_flop hold_first(clk, d, q_hold_first);
    signed_flop setup_first(clk, d, q_setup_first);
    signed_flop unannotated(clk, d, q_unannotated);

    task automatic probe(input bit data, input integer age,
                         input bit notifier, input bit captured);
        clk = 0;
        d = !data;
        #(200-age) d = data;
        #(age) clk = 1;
        #1;
        if (hold_first.notifier !== notifier || setup_first.notifier !== notifier)
            $fatal(1, "incorrect notifier for d=%b, age=%0d", data, age);
        if (q_hold_first !== captured || q_setup_first !== captured || q_unannotated !== data)
            $fatal(1, "incorrect captured data for d=%b, age=%0d: q=%b%b, unannotated=%b",
                   data, age, q_hold_first, q_setup_first, q_unannotated);
        #100;
    endtask

    initial begin
        $sdf_annotate("ivltests/setuphold_sdf_signed_combined.sdf", tb);
        probe(1, 47, 0, 0);  // Too late to capture; no notifier.
        probe(0, 61, 0, 1);
        probe(1, 73, 0, 1);  // Captured, outside the setup window.
        probe(0, 120, 0, 0);
        probe(1, 49, 1, 1);  // Captured, but inside the signed window.
        probe(0, 63, 0, 0);  // Both violations toggle the notifier.
        $display("PASSED");
        $finish;
    end
endmodule
