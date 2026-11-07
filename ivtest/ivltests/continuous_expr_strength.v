module expr_strength(input value, output [15:0] result,
                     output [5:0] supply_result, weak_result);
  wire [3:0] weak_bus;
  wire [3:0] strong_bus = {4{value}};
  wire choose_one = 1'b1;
  wire choose_zero = 1'b0;
  assign (weak0, weak1) weak_bus = {4{value}};

  assign result[0] = weak_bus[0];
  assign result[1] = weak_bus[3:3];
  assign result[2] = choose_one ? weak_bus[0] : 1'b1;
  assign result[3] = choose_zero ? 1'b1 : weak_bus[0];
  assign result[4] = weak_bus[0] << 0;
  assign result[5] = weak_bus[0] >> 0;
  assign result[6] = weak_bus[0] >>> 0;
  assign result[7] = +weak_bus[0];
  assign result[8] = $unsigned(weak_bus[0]);
  assign result[9] = weak_bus[0] + 1'b0;
  assign result[10] = weak_bus[0] | 1'b0;
  assign result[11] = weak_bus[0] & 1'b1;
  assign result[12] = choose_one ? {weak_bus[0]} : 1'b1;
  assign #1 result[13] = choose_one ? weak_bus[0] : 1'b1;
  assign result[14] = weak_bus;
  assign result[15] = {weak_bus[0]};

  assign (supply0, supply1) supply_result[0] = weak_bus[0];
  assign (supply0, supply1) supply_result[1] = choose_one ? weak_bus[0] : 1'b1;
  assign (supply0, supply1) supply_result[2] = weak_bus[0] << 0;
  assign (supply0, supply1) supply_result[3] = {weak_bus[0]};
  assign (supply0, supply1) supply_result[4] = weak_bus[0] + 1'b0;
  assign (supply0, supply1) supply_result[5] = weak_bus;
  assign supply_result = {6{~value}};

  assign (weak0, weak1) weak_result[0] = strong_bus[0];
  assign (weak0, weak1) weak_result[1] = choose_one ? strong_bus[0] : 1'b1;
  assign (weak0, weak1) weak_result[2] = strong_bus[0] << 0;
  assign (weak0, weak1) weak_result[3] = {strong_bus[0]};
  assign (weak0, weak1) weak_result[4] = strong_bus[0] + 1'b0;
  assign (weak0, weak1) weak_result[5] = strong_bus;
endmodule

module transparent_input(input pin);
  pullup(pin);
  initial begin
    #1;
    if (pin !== 1'b1)
      $fatal(1, "selected input port must preserve weak drive");
  end
endmodule

module top;
  reg value = 0;
  wire [15:0] pulled_up, pulled_down;
  wire [5:0] supply_up, supply_down, weak_up, weak_down;
  wire [1:0] weak_port;
  expr_strength up(value, pulled_up, supply_up, weak_up);
  expr_strength down(value, pulled_down, supply_down, weak_down);
  assign (weak0, weak1) weak_port = 2'b00;
  transparent_input port_check(weak_port[0]);
  genvar idx;
  generate
    for (idx = 0; idx < 16; idx = idx + 1) begin: default_pulls
      pullup(pulled_up[idx]);
      pulldown(pulled_down[idx]);
    end
    for (idx = 0; idx < 6; idx = idx + 1) begin: explicit_pulls
      pullup(weak_up[idx]);
      pulldown(weak_down[idx]);
    end
  endgenerate
  initial begin
    #2;
    if (pulled_up !== 16'h0000 || pulled_down !== 16'h0000)
      $fatal(1, "default strong0 must beat pulls: up=%h down=%h", pulled_up, pulled_down);
    if (supply_up !== 6'b000000 || supply_down !== 6'b000000)
      $fatal(1, "explicit supply0 must beat strong1: up=%b down=%b", supply_up, supply_down);
    if (weak_up !== 6'b111111 || weak_down !== 6'b000000)
      $fatal(1, "explicit weak0 must lose to pulls: up=%b down=%b", weak_up, weak_down);
    value = 1;
    #2;
    if (pulled_up !== 16'hffff || pulled_down !== 16'hffff)
      $fatal(1, "default strong1 must beat pulls: up=%h down=%h", pulled_up, pulled_down);
    if (supply_up !== 6'b111111 || supply_down !== 6'b111111)
      $fatal(1, "explicit supply1 must beat strong0: up=%b down=%b", supply_up, supply_down);
    if (weak_up !== 6'b111111 || weak_down !== 6'b000000)
      $fatal(1, "explicit weak1 must lose to pulls: up=%b down=%b", weak_up, weak_down);
    $display("PASSED");
    $finish(0);
  end
endmodule
