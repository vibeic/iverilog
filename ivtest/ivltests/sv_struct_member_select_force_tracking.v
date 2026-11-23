// A select overhanging the MSB still tracks a signal RHS continuously.
module test;
  typedef struct packed { logic [3:0] w; } t;
  t p, q;
  logic [4:0] source;
  initial begin
    source = 5'b11010;
    #1;
    force p.w[4:0] = source;
    assign q.w[4:0] = source;
    #1;
    if (p !== 4'ha || q !== 4'ha) $fatal(1, "first p=%h q=%h", p, q);
    source = 5'b00101;
    #1;
    if (p !== 4'h5 || q !== 4'h5) $fatal(1, "changed p=%h q=%h", p, q);
    release p.w[4:0];
    deassign q.w[4:0];
    p = 4'h7;
    q = 4'h7;
    source = 5'b01110;
    #1;
    if (p !== 4'h7 || q !== 4'h7) $fatal(1, "released p=%h q=%h", p, q);
    $display("PASSED");
  end
endmodule
