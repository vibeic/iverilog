// A member path remains typed even when its outer element is out of bounds.
// Check all three access paths without deriving expectations from other selects.
module test;
  typedef struct packed { logic [0:2] w; } inner_t;
  typedef struct packed { logic hi; inner_t [0:1] a; logic lo; } outer_t;
  outer_t [1:2] p;
  wire outer_t [1:2] n;
  outer_t [1:0][1:0] matrix;
  assign n[1].a[2].w[-1:3] = 5'b11111; // no destination
  assign n[1].a[0].w[-1:3] = 5'b0_101_0;
  initial begin
    p = 16'h1020;
    p[2].a[2].w[-1:3] = 5'b11111;
    if (p !== 16'h1020) $fatal(1, "outside write p=%h", p);
    if ($bits(p[2].a[2].w[-1:3]) != 5 || p[2].a[2].w[-1:3] !== 5'bxxxxx)
      $fatal(1, "outside read has wrong width or value");
    p[2].a[1].w[-1:3] = 5'b1_110_1;
    if (p !== 16'h102c) $fatal(1, "clipped write p=%h", p);
    if (p[2].a[1].w[-1:3] !== 5'bx_110_x) $fatal(1, "clipped read");
    matrix = 32'hff_ff_ff_ff;
    matrix[0][2].hi = 1'b0; // Must not alias matrix[1][0].hi.
    if (matrix !== 32'hff_ff_ff_ff || matrix[0][2].hi !== 1'bx)
      $fatal(1, "outer dimension carried into neighbor");
    #1;
    if (n !== 16'bz101zzzz_zzzzzzzz) $fatal(1, "net n=%b", n);
    $display("PASSED");
  end
endmodule
