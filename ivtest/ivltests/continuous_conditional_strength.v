module top;
  reg source = 0;
  wire [1:0] weak_bus;
  wire choose = 1'b1;
  wire selected;
  assign (weak0, weak1) weak_bus = {source, source};
  assign selected = choose ? weak_bus[0] : 1'b1;
  pullup (selected);
  initial begin
    #1;
    $display("selected=%b/%v", selected, selected);
    if (selected !== 1'b0) $fatal(1, "default assignment strong0 must beat pull1");
    $display("PASSED");
    $finish;
  end
endmodule
