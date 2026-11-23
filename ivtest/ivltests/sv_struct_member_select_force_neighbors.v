module tb;
  typedef struct packed {
    logic [3:0] hi;
    logic [3:0] w;
    logic [3:0] lo;
  } t;
  t p, q;

  initial begin
    p = 12'h405;
    q = 12'h405;
    // Keep the middle four RHS bits, not the low four. Neither of
    // the discarded bits may change the members next to w.
    force p.w[4:-1] = 6'b1_1010_1;
    assign q.w[4:-1] = 6'b1_1010_1;
    #1;
    if (p !== 12'h4a5 || q !== 12'h4a5)
      $fatal(1, "forced p=%h assigned q=%h", p, q);

    // Release/deassign of the padded slice must leave independently
    // held neighboring bits alone, including on subsequent writes.
    force p.hi[0] = 1'b1;
    force p.lo[3] = 1'b1;
    assign q.hi[0] = 1'b1;
    assign q.lo[3] = 1'b1;
    release p.w[4:-1];
    deassign q.w[4:-1];
    p = 12'h426;
    q = 12'h426;
    #1;
    if (p !== 12'h52e || q !== 12'h52e)
      $fatal(1, "neighbor controls lost: p=%h q=%h", p, q);

    $display("PASSED");
  end
endmodule
