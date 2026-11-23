// Clip both ends of an ascending member. The link uses the middle RHS
// bits, including on updates, and ignores further writes to empty slices.
module test;
  typedef struct packed { logic [2:5] w; } t;
  t p, q;
  logic [7:0] source;
  initial begin
    source = 8'b11_1001_00;
    #1;
    force p.w[0:7] = source;
    assign q.w[0:7] = source;
    #1;
    if (p !== 4'h9 || q !== 4'h9) $fatal(1, "first p=%h q=%h", p, q);
    assign q.w[6] = 1'b1;
    source = 8'b00_0110_11;
    #1;
    if (p !== 4'h6 || q !== 4'h6) $fatal(1, "changed p=%h q=%h", p, q);
    release p.w[0:7];
    deassign q.w[0:7];
    p = 4'h7;
    q = 4'h7;
    source = 8'b11_1100_00;
    #1;
    if (p !== 4'h7 || q !== 4'h7) $fatal(1, "released p=%h q=%h", p, q);
    $display("PASSED");
  end
endmodule
