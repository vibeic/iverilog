// -ginterconnect puts a buffer on every module port. The buffer passes on a
// part-select value as it gets it, so the net it drives must take one, as the
// net of the direct connection does. Ports that do carry drive strengths
// keep them. The gold file is the output without -ginterconnect.
module tb;
  logic clk, inp, a, oe;
  logic [16:0] src;
  wire [16:0] arr;
  wire [7:0] bytes;
  wire p_weak, p_pull, p_float;

  shifter u_sh (.clk(clk), .inp(inp), .arr_out(arr));
  bytewise u_by (.lo(src[3:0]), .hi(src[7:4]), .y(bytes));
  pads u_pad (.a(a), .oe(oe), .p_weak(p_weak), .p_pull(p_pull), .p_float(p_float));

  always #5 clk = ~clk;

  initial begin
    src = 17'b01101110010011011;
    clk = 1'b1; a = 1'b1; oe = 1'b1;
    #5;
    for (int i = 0; i < 17; i = i + 1)
      #10 inp = src[i];
    #5;
    $display("%0t: arr=%b bytes=%b", $time, arr, bytes);
    $display("%0t: weak %v/%v pull %v/%v float %v/%v", $time,
             p_weak, u_pad.p_weak, p_pull, u_pad.p_pull, p_float, u_pad.p_float);
    oe = 1'b0;
    #1 $display("%0t: weak %v/%v pull %v/%v float %v/%v", $time,
                p_weak, u_pad.p_weak, p_pull, u_pad.p_pull, p_float, u_pad.p_float);
    $finish(0);
  end
endmodule

// The output net is written one bit by a continuous assignment and the
// rest by a procedural part-select (the vvp_recv_vec4_pv shape).
module shifter(input wire logic clk, input wire logic inp,
               output wire logic [16:0] arr_out);
  logic [16:0] arr;
  always begin
    arr[15:0] <= arr[16:1];
    @(clk); wait (clk == 1'b1);
  end
  assign arr[16] = inp;
  assign arr_out = arr;
endmodule

// Each half of the output port is driven by its own part-select.
module bytewise(input wire [3:0] lo, input wire [3:0] hi, output wire [7:0] y);
  assign y[3:0] = lo;
  assign y[7:4] = hi;
endmodule

module pads(input wire a, input wire oe, output wire p_weak,
            output wire p_pull, output tri1 p_float);
  bufif1 (weak0, weak1) (p_weak, a, oe);
  bufif1 (p_pull, a, oe);
  pullup (p_pull);
endmodule
