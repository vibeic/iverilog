module tb;
  typedef struct packed { logic [3:0] w; logic [3:0] lo; } t;
  t p, q;

  initial begin
    // The out-of-range MSB must not prevent either operation.
    p = 8'h05;
    q = 8'h05;
    force p.w[4:2] = 3'b011;
    assign q.w[4:2] = 3'b011;
    #1;
    if (p !== 8'hc5 || q !== 8'hc5)
      $fatal(1, "forced p=%h assigned q=%h", p, q);
    release p.w[4:2];
    deassign q.w[4:2];
    p = 8'h05;
    q = 8'h05;
    #1;
    if (p !== 8'h05 || q !== 8'h05)
      $fatal(1, "released p=%h deassigned q=%h", p, q);

    $display("PASSED");
  end
endmodule
