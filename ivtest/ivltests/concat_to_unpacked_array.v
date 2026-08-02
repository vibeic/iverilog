// Assigning a brace CONCATENATION to an UNPACKED ARRAY.
//
// Strict IEEE 1800 wants the assignment-pattern form '{...} here, but the major
// commercial simulators also accept the concat form and map each brace element
// onto one array element, so testbenches in the wild use it. Before the
// type-directed PEConcat::elaborate_expr(ivl_type_t) overload existed, this
// aborted the whole elaboration with
//
//   internal error: I don't know how to elaborate(ivl_type_t) this expression
//
// Covers both declared range directions: the leftmost brace element is the most
// significant one, so it lands on element 0 of an ascending range [0:N] and on
// the highest index of a descending range [N:0].

module concat_to_unpacked_array();

   reg [7:0] asc [0:2];
   reg [7:0] desc [2:0];
   reg [7:0] wide [0:9];

   integer i;
   reg ok;

   initial begin
      ok = 1'b1;

      asc = {8'd1, 8'd2, 8'd3};
      if (asc[0] !== 8'd1 || asc[1] !== 8'd2 || asc[2] !== 8'd3) begin
         $display("FAILED -- asc = {%0d, %0d, %0d}", asc[0], asc[1], asc[2]);
         ok = 1'b0;
      end

      desc = {8'd1, 8'd2, 8'd3};
      if (desc[2] !== 8'd1 || desc[1] !== 8'd2 || desc[0] !== 8'd3) begin
         $display("FAILED -- desc = {%0d, %0d, %0d}", desc[2], desc[1], desc[0]);
         ok = 1'b0;
      end

      wide = {8'd1, 8'd1, 8'd2, 8'd4, 8'd8,
              8'd16, 8'd32, 8'd64, 8'd128, 8'd1};
      for (i = 0; i < 10; i = i + 1)
         if (wide[i] === 8'bx) begin
            $display("FAILED -- wide[%0d] is x", i);
            ok = 1'b0;
         end
      if (wide[0] !== 8'd1 || wide[8] !== 8'd128 || wide[9] !== 8'd1) begin
         $display("FAILED -- wide endpoints %0d %0d %0d",
                  wide[0], wide[8], wide[9]);
         ok = 1'b0;
      end

      if (ok) $display("PASSED");
   end

endmodule
