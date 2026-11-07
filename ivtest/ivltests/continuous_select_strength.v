`timescale 1ns/1ps
module top;
  reg [3:0] source = 4'b0000;
  wire [3:0] weak_bus;
  wire selected, truncated, explicit_pull, explicit_weak, buffered;
  wire [1:0] selected_pair, concatenated;
  wire single_selected, repeated_selected;
  wire single_whole;
  assign (weak0, weak1) weak_bus = source;
  assign selected = weak_bus[0];
  assign truncated = weak_bus;
  assign selected_pair = weak_bus[2:1];
  assign concatenated = {weak_bus[1], weak_bus[0]};
  assign single_selected = {weak_bus[0]};
  assign repeated_selected = {1{weak_bus[0]}};
  assign single_whole = {weak_bus};
  assign (pull0, pull1) explicit_pull = weak_bus[1];
  assign (weak0, weak1) explicit_weak = weak_bus[1];
  buf (buffered, weak_bus[0]);
  pullup (selected);
  pullup (truncated);
  pullup (selected_pair[0]);
  pullup (selected_pair[1]);
  pullup (explicit_pull);
  pullup (buffered);
  pullup (explicit_weak);
  pullup (concatenated[0]);
  pullup (concatenated[1]);
  pullup (single_selected);
  pullup (repeated_selected);
  pullup (single_whole);
  initial begin
    #1;
    if (single_selected !== 1'b0 || repeated_selected !== 1'b0 || single_whole !== 1'b0)
      $fatal(1, "single-element concatenation must drive strong0");
    if (selected !== 1'b0 || truncated !== 1'b0 || selected_pair !== 2'b00
        || concatenated !== 2'b00)
      $fatal(1, "default assignment drive must beat pull1");
    if (explicit_pull !== 1'bx || explicit_weak !== 1'b1 || buffered !== 1'b0)
      $fatal(1, "explicit pull drive and buf drive must resolve independently");
    source = 4'b1111;
    #1;
    if (single_selected !== 1'b1 || repeated_selected !== 1'b1 || single_whole !== 1'b1)
      $fatal(1, "single-element concatenation must follow source");
    if (selected !== 1'b1 || truncated !== 1'b1 || selected_pair !== 2'b11
        || concatenated !== 2'b11 || explicit_pull !== 1'b1
        || explicit_weak !== 1'b1 || buffered !== 1'b1)
      $fatal(1, "assignment must follow source");
    source = 4'bzzzz;
    #1;
    if (single_selected !== 1'b1 || repeated_selected !== 1'b1 || single_whole !== 1'b1)
      $fatal(1, "single-element concatenation must leave pull1");
    if (selected !== 1'b1 || truncated !== 1'b1 || selected_pair !== 2'b11
        || concatenated !== 2'b11 || explicit_pull !== 1'b1
        || explicit_weak !== 1'b1 || buffered !== 1'bx)
      $fatal(1, "high impedance must leave pull1");
    $display("PASSED");
    $finish(0);
  end
endmodule
