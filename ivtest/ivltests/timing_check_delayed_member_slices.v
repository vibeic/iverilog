// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ps
module tb;
  typedef struct packed {
    logic [3:0] hi;
    logic [-2:1] w;
    logic [3:0] lo;
  } asc_t;
  typedef struct packed { logic [1:0] v; } elem_t;
  typedef struct packed {
    logic [3:0] hi;
    elem_t [3:0] w;
    logic [3:0] lo;
  } array_t;
  reg clk = 0, nt;
  wire en = 1, cdel;
  reg [1:0] d = 2'b10;
  reg [3:0] a = 4'b0101;
  asc_t src;
  wire asc_t up, down;
  wire [1:0] read_up, read_down, read_elem;
  wire array_t delayed_array;
  wire [-2:1] standalone;
  initial src = 12'b1111_1001_0110;
  specify
    $setuphold(posedge clk, posedge d, 1, 1, nt, en, en, cdel, standalone[-2 +: 2]);
    $setuphold(posedge clk, posedge d, 1, 1, nt, en, en, cdel, up.w[-2 +: 2]);
    $setuphold(posedge clk, posedge d, 1, 1, nt, en, en, cdel, down.w[1 -: 2]);
    $setuphold(posedge clk, posedge src.w[-2 +: 2], 1, 1, nt, en, en, cdel, read_up);
    $recrem(posedge clk, posedge src.w[1 -: 2], 1, 1, nt, en, en, cdel, read_down);
    $setuphold(posedge clk, posedge a, 1, 1, nt, en, en, cdel, delayed_array.w[0 +: 2]);
    $recrem(posedge clk, posedge delayed_array.w[1].v, 1, 1, nt, en, en, cdel, read_elem);
  endspecify
  task check;
    begin
      if (standalone !== {d, 2'bzz} ||
          up !== {4'bzzzz, d, 2'bzz, 4'bzzzz} ||
          down !== {4'bzzzz, 2'bzz, d, 4'bzzzz} ||
          read_up !== 2'b10 || read_down !== 2'b01 ||
          delayed_array !== {8'bzzzzzzzz, a, 4'bzzzz} || read_elem !== a[3:2]) begin
        $display("FAILED standalone=%b up=%b down=%b read_up=%b read_down=%b array=%b elem=%b",
                 standalone, up, down, read_up, read_down, delayed_array, read_elem);
        $fatal(1, "incorrect packed delayed-terminal slice");
      end
    end
  endtask
  initial begin
    #1 check;
    d = ~d; a = ~a;
    #1 check;
    $display("PASSED");
  end
endmodule
