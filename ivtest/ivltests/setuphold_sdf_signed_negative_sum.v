// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ps/1ps
// A data-enable flop declares its checks like a sky130 edfxtp cell model:
// combined windows with delayed reference and data. The SDF limits are that
// cell's slow-corner values. The DE rising pair has setup 328 and hold -478:
// the sum is negative, so no delayed-signal solution exists and
// IEEE 1364-2005 15.5.1 evaluates the hold as 0 (window 328 ps before the
// clock edge up to the edge). Every other pair is a valid signed window and
// keeps its negative limit. The RECREM pair resolves the same way.
module de_flop(input clk, d, de);
    reg notifier = 0;
    wire delayed_clk, delayed_d, delayed_de;
    specify
        $setuphold(posedge clk, posedge d, 0, 0, notifier, , , delayed_clk, delayed_d);
        $setuphold(posedge clk, negedge d, 0, 0, notifier, , , delayed_clk, delayed_d);
        $setuphold(posedge clk, posedge de, 0, 0, notifier, , , delayed_clk, delayed_de);
        $setuphold(posedge clk, negedge de, 0, 0, notifier, , , delayed_clk, delayed_de);
    endspecify
endmodule

module rr_flop(input clk, r);
    reg notifier = 0;
    wire delayed_clk, delayed_r;
    specify
        $recrem(posedge r, posedge clk, 0, 0, notifier, , , delayed_r, delayed_clk);
    endspecify
endmodule

module tb;
    localparam PIN_D = 0, PIN_DE = 1, PIN_R = 2;
    reg clk = 0, d = 0, de = 0, r = 0;
    de_flop hold_first(clk, d, de);
    de_flop setup_first(clk, d, de);
    de_flop combined(clk, d, de);
    rr_flop reset_flop(clk, r);

    function automatic [3:0] notifiers();
        return {hold_first.notifier, setup_first.notifier,
                combined.notifier, reset_flop.notifier};
    endfunction

    task automatic drive(input integer pin, input bit value);
        case (pin)
            PIN_D: d = value;
            PIN_DE: de = value;
            default: r = value;
        endcase
    endtask

    // One edge of `pin` to `value`, `age` ps before the rising clock edge
    // (a negative age is after it); every other edge is far from the clock.
    task automatic probe(input integer pin, input bit value, input integer age,
                         input bit violation);
        reg [3:0] seen, expected;
        clk = 0;
        drive(pin, !value);
        #2000 seen = notifiers();
        if (age >= 0) begin
            #(1000 - age) drive(pin, value);
            #(age) clk = 1;
        end else begin
            #1000 clk = 1;
            #(-age) drive(pin, value);
        end
        #1000;
        expected = pin == PIN_R ? {3'b000, violation} : {violation, violation, violation, 1'b0};
        if ((notifiers() ^ seen) !== expected)
            $fatal(1, "pin %0d to %b at %0d ps: notifier changes %b, expected %b",
                   pin, value, age, notifiers() ^ seen, expected);
    endtask

    initial begin
        $sdf_annotate("ivltests/setuphold_sdf_signed_negative_sum.sdf", tb);
        probe(PIN_DE, 1, 200, 1);   // Inside the setup window of the resolved pair.
        probe(PIN_DE, 1, 400, 0);   // Before it.
        probe(PIN_DE, 1, -100, 0);  // After the clock edge: hold evaluated as 0.
        probe(PIN_DE, 0, 400, 1);   // Inside the signed window 499..368 ps before.
        probe(PIN_DE, 0, 300, 0);   // After that window ends before the clock.
        probe(PIN_D, 1, 300, 1);    // Inside the signed window 338..293 ps before.
        probe(PIN_D, 1, 250, 0);    // After that window ends before the clock.
        probe(PIN_R, 1, 50, 1);     // Inside the recovery window of the resolved pair.
        probe(PIN_R, 1, 200, 0);
        probe(PIN_R, 1, -50, 0);    // After the clock edge: removal evaluated as 0.
        $display("PASSED");
        $finish;
    end
endmodule
