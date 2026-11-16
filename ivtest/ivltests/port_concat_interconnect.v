// Later concatenated members must coerce through inout placeholders too.
module outpad(input wire a, inout wire pad);
  bufif1 (pad, a, 1'b1);
endmodule

module inpad(inout wire pad, output wire y);
  buf (y, pad);
endmodule

module driver(.p({a, b}));
  input a, b;
  outpad pad(1'b1, b);
endmodule

module receiver(.p({a, b}), y);
  output a, b;
  output y;
  assign a = ~b;
  inpad pad(b, y);
endmodule

module test;
  wire [1:0] driven, received;
  wire y;
  driver d(driven);
  receiver r(received, y);
  assign received[0] = 1'b0;

  initial begin
    #1;
    if (driven === 2'bz1 && received === 2'b10 && y === 1'b0)
      $display("PASSED");
    else
      $display("FAILED: driven=%b received=%b y=%b", driven, received, y);
  end
endmodule
