// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// Procedural writes to bit and part selects of packed struct members.
// Expected values were computed independently from the declared ranges
// (IEEE 1800-2017 7.2.1, 7.4.1, 11.5.1), not by reading selects back.

module test;
  typedef struct packed { logic [1:0] a; logic [0:2] b; } in_t;
  typedef struct packed { logic [3:0] hi; logic [0:3] w; logic [-1:-4] n; logic [1:0][0:2] pa; logic [0:1][2:0] qa; in_t s; in_t [1:0] ar; in_t [0:1] ra; logic [3:0] lo; } p_t;
  integer errors = 0;
  p_t D0;
  initial begin D0 = 53'b11001000101111111001011011101111101101110010010100000; D0.ar[0] = 5'b11000; end
  p_t D1;
  initial begin D1 = 53'b01101100110111010001101000000101100010010111011100010; D1.ar[0].a[0:0] = 1'b1; end
  p_t D2;
  initial begin D2 = 53'b11100101111001000011011110100001110110110101101100101; D2.ar[0].a[0] = 1'b0; end
  p_t D3;
  initial begin D3 = 53'b11110001011010000010110111000010100001101100000010011; D3.ar[0].a[1:0] = 2'b10; end
  p_t D4;
  initial begin D4 = 53'b10100010110010001001010000010001101101110110011100110; D4.ar[0].b = 3'b110; end
  p_t D5;
  initial begin D5 = 53'b10001001111011101100111101111100000001010101101000100; D5.ar[0].b[0] = 1'b1; end
  p_t D6;
  initial begin D6 = 53'b00100100000011111011110001000101010000000101000000110; D6.ar[0].b[2:2] = 1'b1; end
  p_t D7;
  initial begin D7 = 53'b11111101001101010000011110110100001011001001110101001; D7.ar[0].b[2] = 1'b1; end
  p_t D8;
  initial begin D8 = 53'b01000010001110101110000100110110101101011101000001011; D8.ar[1:1] = 5'b00100; end
  p_t D9;
  initial begin D9 = 53'b10100110011101101000010110100001000100010101000000110; D9.ar[1] = 5'b11010; end
  p_t D10;
  initial begin D10 = 53'b11001100101111100001001101101011001000011000110101100; D10.ar[1].a[1:0] = 2'b01; end
  p_t D11;
  initial begin D11 = 53'b11100001000111100001000110110010101011010011010011010; D11.ar[1].b = 3'b010; end
  p_t D12;
  initial begin D12 = 53'b01000111110100011110110111111001001100010000010101101; D12.ar[1].b[0:1] = 2'b11; end
  p_t D13;
  initial begin D13 = 53'b01000100000010011111001011100010011110111010111010111; D13.ar[1].b[1:2] = 2'b00; end
  p_t D14;
  initial begin D14 = 53'b00101110110101111010010111111011011010100110110110010; D14.ar[1].b[1] = 1'b1; end
  p_t D15;
  initial begin D15 = 53'b10000101101001111010010000011100011011011000000011001; D15.hi = 4'b1000; end
  p_t D16;
  initial begin D16 = 53'b01001011100011101010001010000111111101100111101100001; D16.hi[1] = 1'b1; end
  p_t D17;
  initial begin D17 = 53'b00101111011101101010101111011010111010100011010010000; D17.hi[2] = 1'b1; end
  p_t D18;
  initial begin D18 = 53'b00000100010001001010111011000010010110110001110100001; D18.lo[0:0] = 1'b0; end
  p_t D19;
  initial begin D19 = 53'b01011110100111010101010101111010001000101100110110010; D19.lo[1:1] = 1'b1; end
  p_t D20;
  initial begin D20 = 53'b00100011110100010100101001010011110111001000001001101; D20.lo[3:3] = 1'b1; end
  p_t D21;
  initial begin D21 = 53'b00000000100000111101111101110100111111000011001101111; D21.n[-1:-2] = 2'b00; end
  p_t D22;
  initial begin D22 = 53'b11001100001011111010010000010011000111100011011001111; D22.n[-3:-3] = 1'b1; end
  p_t D23;
  initial begin D23 = 53'b00011101001011111010101001110101100010110110101111110; D23.n[-4:-4] = 1'b1; end
  p_t D24;
  initial begin D24 = 53'b10001001101111001100001100100110010000001111011001011; D24.n[-4] = 1'b0; end
  p_t D25;
  initial begin D25 = 53'b01010010111111000111110110111100000001000010000111100; D25.pa[0] = 3'b110; end
  p_t D26;
  initial begin D26 = 53'b01011110100111001011100110110100000011100100001111110; D26.pa[0][0:1] = 2'b01; end
  p_t D27;
  initial begin D27 = 53'b00000110111011101010101011001110110010001000110111011; D27.pa[0][0] = 1'b0; end
  p_t D28;
  initial begin D28 = 53'b00101001010010011010001100001110111010001111000000000; D28.pa[0][2:2] = 1'b1; end
  p_t D29;
  initial begin D29 = 53'b01100100011011100111011010011110100001111101111110010; D29.pa[0][2] = 1'b1; end
  p_t D30;
  initial begin D30 = 53'b01110100100010100111110110001001101110100101011101100; D30.pa[1:0] = 6'b110100; end
  p_t D31;
  initial begin D31 = 53'b00011011111001101000101111110001110000001001010100111; D31.pa[1][0:2] = 3'b111; end
  p_t D32;
  initial begin D32 = 53'b00000011101111100000010011000101001100100011011100011; D32.pa[1][1:2] = 2'b11; end
  p_t D33;
  initial begin D33 = 53'b11100000110101111100011110000011001011110000011100111; D33.pa[1][2:2] = 1'b1; end
  p_t D34;
  initial begin D34 = 53'b10111011111001100001101001010000110101001001111001010; D34.qa[0] = 3'b011; end
  p_t D35;
  initial begin D35 = 53'b10000100000001110001110011011011011011000111011110001; D35.qa[0][0:0] = 1'b1; end
  p_t D36;
  initial begin D36 = 53'b00110111001000000110010000100000000001000100101100111; D36.qa[0][0] = 1'b1; end
  p_t D37;
  initial begin D37 = 53'b01100000010101001111000000111111100001001000000101011; D37.qa[0][1:0] = 2'b00; end
  p_t D38;
  initial begin D38 = 53'b11110111001010111101001111110010110000100000101111001; D38.qa[0][2:1] = 2'b10; end
  p_t D39;
  initial begin D39 = 53'b10110101100110110100000110101110110110001100110011101; D39.qa[1:1] = 3'b000; end
  p_t D40;
  initial begin D40 = 53'b01101011011101000101011100010101110010110100110001100; D40.qa[1] = 3'b000; end
  p_t D41;
  initial begin D41 = 53'b00110110001100100111111011010110000101010001011100110; D41.qa[1][0] = 1'b0; end
  p_t D42;
  initial begin D42 = 53'b00000110001110111111011100001100111001011010110110011; D42.qa[1][1] = 1'b1; end
  p_t D43;
  initial begin D43 = 53'b01000110011100101100000101111010100110011101110010100; D43.qa[1][2:0] = 3'b110; end
  p_t D44;
  initial begin D44 = 53'b10001101001011101110001001111101000001011011001000100; D44.qa[1][2] = 1'b1; end
  p_t D45;
  initial begin D45 = 53'b11110010001000100110101010100110111011000101101111000; D45.ra[0:1] = 10'b1000111101; end
  p_t D46;
  initial begin D46 = 53'b01111001100011010010011010001101011011011000110100110; D46.ra[0] = 5'b01011; end
  p_t D47;
  initial begin D47 = 53'b10011011011000010100000001011101110000100110101011101; D47.ra[0].a[1:1] = 1'b1; end
  p_t D48;
  initial begin D48 = 53'b11000010001110100001111101110011110011001100111010011; D48.ra[0].b[0:1] = 2'b10; end
  p_t D49;
  initial begin D49 = 53'b01001100010111110100010100001110100001000011011101001; D49.ra[0].b[0:2] = 3'b100; end
  p_t D50;
  initial begin D50 = 53'b00110110101111101011010010100010101101011101001111010; D50.ra[0].b[2:2] = 1'b0; end
  p_t D51;
  initial begin D51 = 53'b01001010011000111110010111100000010101010001100011111; D51.ra[0].b[2] = 1'b0; end
  p_t D52;
  initial begin D52 = 53'b11111100110101101010000000101001110101000100010010100; D52.ra[1:1] = 5'b01010; end
  p_t D53;
  initial begin D53 = 53'b10000001011101111010101000010100100110000100000111111; D53.ra[1] = 5'b00000; end
  p_t D54;
  initial begin D54 = 53'b00010111011110011010010000000001101101110001000000111; D54.ra[1].a[0] = 1'b0; end
  p_t D55;
  initial begin D55 = 53'b01111110000010010110100111100001011011000010001110100; D55.ra[1].a[1:0] = 2'b01; end
  p_t D56;
  initial begin D56 = 53'b10011000110001110100100000111011101101000010110110100; D56.ra[1].a[1:1] = 1'b1; end
  p_t D57;
  initial begin D57 = 53'b11110101001001100000101001010111111001100001110100110; D57.ra[1].b[1:2] = 2'b00; end
  p_t D58;
  initial begin D58 = 53'b00000000110100110100010010000111000111001111110011001; D58.ra[1].b[1] = 1'b0; end
  p_t D59;
  initial begin D59 = 53'b00100000000000111010011000001100001110000110010001111; D59.ra[1].b[2] = 1'b0; end
  p_t D60;
  initial begin D60 = 53'b01001111101110100010100000001001011000101100110111010; D60.s = 5'b10101; end
  p_t D61;
  initial begin D61 = 53'b10100101110011111100001111010101000011111110100011001; D61.s.a = 2'b00; end
  p_t D62;
  initial begin D62 = 53'b01010111010111010101111100110110000010011001100100010; D62.s.a[0] = 1'b1; end
  p_t D63;
  initial begin D63 = 53'b01111110011111001100000000011010111110110000000000110; D63.s.a[1:1] = 1'b1; end
  p_t D64;
  initial begin D64 = 53'b10010000100011100110011100001001010110110010111111111; D64.s.b[0:2] = 3'b000; end
  p_t D65;
  initial begin D65 = 53'b00010011111110010001010100110110101011010100111011101; D65.s.b[1:1] = 1'b0; end
  p_t D66;
  initial begin D66 = 53'b11100110000000001111111001100100110001111000011010101; D66.s.b[1:2] = 2'b01; end
  p_t D67;
  initial begin D67 = 53'b01111001111101010110111010000000011101101000001100000; D67.s.b[1] = 1'b0; end
  p_t D68;
  initial begin D68 = 53'b11101010100101100000001001100100101101011001111110101; D68.w = 4'b1111; end
  p_t D69;
  initial begin D69 = 53'b00110011100101111000101110011001010110100001001100100; D69.w[0:0] = 1'b1; end
  p_t D70;
  initial begin D70 = 53'b10101111001000100110011000010111100100101010101101100; D70.w[0:1] = 2'b11; end
  p_t D71;
  initial begin D71 = 53'b11011100111111010110101010111101001101010110110000101; D71.w[0:2] = 3'b111; end
  p_t D72;
  initial begin D72 = 53'b11110100101001010111110110110100011000001101110001100; D72.w[0] = 1'b0; end
  p_t D73;
  initial begin D73 = 53'b10100011001111011101100000111100111100000010000110001; D73.w[1:1] = 1'b0; end
  p_t D74;
  initial begin D74 = 53'b01010111100101010001000001010000110011011111001101111; D74.w[1:2] = 2'b01; end
  p_t D75;
  initial begin D75 = 53'b10001111000001101110101010100100001101011011011111110; D75.w[1] = 1'b1; end
  p_t D76;
  initial begin D76 = 53'b10100001001010011101010101010001100011000001111001110; D76.w[2:3] = 2'b00; end
  p_t D77;
  initial begin D77 = 53'b11100010100001101100101111001010101010001000100010101; D77.w[2] = 1'b1; end
  p_t D78;
  initial begin D78 = 53'b00001001011001010011100000000100011111100001010010100; D78.w[3:3] = 1'b1; end
  p_t D79;
  initial begin D79 = 53'b00001100110111011000000000100110100110101000100111011; D79.w[3] = 1'b0; end
  initial begin
    #1;
    if (D0 !== 53'b11001000101111111001011011101111101100010010010100000) begin
      $display("FAILED D0.ar[0]: got %b", D0);
      errors = errors + 1;
    end
    if (D1 !== 53'b01101100110111010001101000000101100110010111011100010) begin
      $display("FAILED D1.ar[0].a[0:0]: got %b", D1);
      errors = errors + 1;
    end
    if (D2 !== 53'b11100101111001000011011110100001110010110101101100101) begin
      $display("FAILED D2.ar[0].a[0]: got %b", D2);
      errors = errors + 1;
    end
    if (D3 !== 53'b11110001011010000010110111000010101001101100000010011) begin
      $display("FAILED D3.ar[0].a[1:0]: got %b", D3);
      errors = errors + 1;
    end
    if (D4 !== 53'b10100010110010001001010000010001101111010110011100110) begin
      $display("FAILED D4.ar[0].b: got %b", D4);
      errors = errors + 1;
    end
    if (D5 !== 53'b10001001111011101100111101111100000011010101101000100) begin
      $display("FAILED D5.ar[0].b[0]: got %b", D5);
      errors = errors + 1;
    end
    if (D6 !== 53'b00100100000011111011110001000101010000100101000000110) begin
      $display("FAILED D6.ar[0].b[2:2]: got %b", D6);
      errors = errors + 1;
    end
    if (D7 !== 53'b11111101001101010000011110110100001011101001110101001) begin
      $display("FAILED D7.ar[0].b[2]: got %b", D7);
      errors = errors + 1;
    end
    if (D8 !== 53'b01000010001110101110000100110001001101011101000001011) begin
      $display("FAILED D8.ar[1:1]: got %b", D8);
      errors = errors + 1;
    end
    if (D9 !== 53'b10100110011101101000010110100110100100010101000000110) begin
      $display("FAILED D9.ar[1]: got %b", D9);
      errors = errors + 1;
    end
    if (D10 !== 53'b11001100101111100001001101101011001000011000110101100) begin
      $display("FAILED D10.ar[1].a[1:0]: got %b", D10);
      errors = errors + 1;
    end
    if (D11 !== 53'b11100001000111100001000110110010101011010011010011010) begin
      $display("FAILED D11.ar[1].b: got %b", D11);
      errors = errors + 1;
    end
    if (D12 !== 53'b01000111110100011110110111111001101100010000010101101) begin
      $display("FAILED D12.ar[1].b[0:1]: got %b", D12);
      errors = errors + 1;
    end
    if (D13 !== 53'b01000100000010011111001011100010001110111010111010111) begin
      $display("FAILED D13.ar[1].b[1:2]: got %b", D13);
      errors = errors + 1;
    end
    if (D14 !== 53'b00101110110101111010010111111011111010100110110110010) begin
      $display("FAILED D14.ar[1].b[1]: got %b", D14);
      errors = errors + 1;
    end
    if (D15 !== 53'b10000101101001111010010000011100011011011000000011001) begin
      $display("FAILED D15.hi: got %b", D15);
      errors = errors + 1;
    end
    if (D16 !== 53'b01101011100011101010001010000111111101100111101100001) begin
      $display("FAILED D16.hi[1]: got %b", D16);
      errors = errors + 1;
    end
    if (D17 !== 53'b01101111011101101010101111011010111010100011010010000) begin
      $display("FAILED D17.hi[2]: got %b", D17);
      errors = errors + 1;
    end
    if (D18 !== 53'b00000100010001001010111011000010010110110001110100000) begin
      $display("FAILED D18.lo[0:0]: got %b", D18);
      errors = errors + 1;
    end
    if (D19 !== 53'b01011110100111010101010101111010001000101100110110010) begin
      $display("FAILED D19.lo[1:1]: got %b", D19);
      errors = errors + 1;
    end
    if (D20 !== 53'b00100011110100010100101001010011110111001000001001101) begin
      $display("FAILED D20.lo[3:3]: got %b", D20);
      errors = errors + 1;
    end
    if (D21 !== 53'b00000000000000111101111101110100111111000011001101111) begin
      $display("FAILED D21.n[-1:-2]: got %b", D21);
      errors = errors + 1;
    end
    if (D22 !== 53'b11001100001011111010010000010011000111100011011001111) begin
      $display("FAILED D22.n[-3:-3]: got %b", D22);
      errors = errors + 1;
    end
    if (D23 !== 53'b00011101001111111010101001110101100010110110101111110) begin
      $display("FAILED D23.n[-4:-4]: got %b", D23);
      errors = errors + 1;
    end
    if (D24 !== 53'b10001001101011001100001100100110010000001111011001011) begin
      $display("FAILED D24.n[-4]: got %b", D24);
      errors = errors + 1;
    end
    if (D25 !== 53'b01010010111111011011110110111100000001000010000111100) begin
      $display("FAILED D25.pa[0]: got %b", D25);
      errors = errors + 1;
    end
    if (D26 !== 53'b01011110100111001011100110110100000011100100001111110) begin
      $display("FAILED D26.pa[0][0:1]: got %b", D26);
      errors = errors + 1;
    end
    if (D27 !== 53'b00000110111011101010101011001110110010001000110111011) begin
      $display("FAILED D27.pa[0][0]: got %b", D27);
      errors = errors + 1;
    end
    if (D28 !== 53'b00101001010010011110001100001110111010001111000000000) begin
      $display("FAILED D28.pa[0][2:2]: got %b", D28);
      errors = errors + 1;
    end
    if (D29 !== 53'b01100100011011100111011010011110100001111101111110010) begin
      $display("FAILED D29.pa[0][2]: got %b", D29);
      errors = errors + 1;
    end
    if (D30 !== 53'b01110100100011010011110110001001101110100101011101100) begin
      $display("FAILED D30.pa[1:0]: got %b", D30);
      errors = errors + 1;
    end
    if (D31 !== 53'b00011011111011101000101111110001110000001001010100111) begin
      $display("FAILED D31.pa[1][0:2]: got %b", D31);
      errors = errors + 1;
    end
    if (D32 !== 53'b00000011101111100000010011000101001100100011011100011) begin
      $display("FAILED D32.pa[1][1:2]: got %b", D32);
      errors = errors + 1;
    end
    if (D33 !== 53'b11100000110101111100011110000011001011110000011100111) begin
      $display("FAILED D33.pa[1][2:2]: got %b", D33);
      errors = errors + 1;
    end
    if (D34 !== 53'b10111011111001100001101001010000110101001001111001010) begin
      $display("FAILED D34.qa[0]: got %b", D34);
      errors = errors + 1;
    end
    if (D35 !== 53'b10000100000001110001110011011011011011000111011110001) begin
      $display("FAILED D35.qa[0][0:0]: got %b", D35);
      errors = errors + 1;
    end
    if (D36 !== 53'b00110111001000000110110000100000000001000100101100111) begin
      $display("FAILED D36.qa[0][0]: got %b", D36);
      errors = errors + 1;
    end
    if (D37 !== 53'b01100000010101001110000000111111100001001000000101011) begin
      $display("FAILED D37.qa[0][1:0]: got %b", D37);
      errors = errors + 1;
    end
    if (D38 !== 53'b11110111001010111110001111110010110000100000101111001) begin
      $display("FAILED D38.qa[0][2:1]: got %b", D38);
      errors = errors + 1;
    end
    if (D39 !== 53'b10110101100110110100000010101110110110001100110011101) begin
      $display("FAILED D39.qa[1:1]: got %b", D39);
      errors = errors + 1;
    end
    if (D40 !== 53'b01101011011101000101000000010101110010110100110001100) begin
      $display("FAILED D40.qa[1]: got %b", D40);
      errors = errors + 1;
    end
    if (D41 !== 53'b00110110001100100111111011010110000101010001011100110) begin
      $display("FAILED D41.qa[1][0]: got %b", D41);
      errors = errors + 1;
    end
    if (D42 !== 53'b00000110001110111111011100001100111001011010110110011) begin
      $display("FAILED D42.qa[1][1]: got %b", D42);
      errors = errors + 1;
    end
    if (D43 !== 53'b01000110011100101100011001111010100110011101110010100) begin
      $display("FAILED D43.qa[1][2:0]: got %b", D43);
      errors = errors + 1;
    end
    if (D44 !== 53'b10001101001011101110011001111101000001011011001000100) begin
      $display("FAILED D44.qa[1][2]: got %b", D44);
      errors = errors + 1;
    end
    if (D45 !== 53'b11110010001000100110101010100110111011010001111011000) begin
      $display("FAILED D45.ra[0:1]: got %b", D45);
      errors = errors + 1;
    end
    if (D46 !== 53'b01111001100011010010011010001101011011001011110100110) begin
      $display("FAILED D46.ra[0]: got %b", D46);
      errors = errors + 1;
    end
    if (D47 !== 53'b10011011011000010100000001011101110000110110101011101) begin
      $display("FAILED D47.ra[0].a[1:1]: got %b", D47);
      errors = errors + 1;
    end
    if (D48 !== 53'b11000010001110100001111101110011110011001100111010011) begin
      $display("FAILED D48.ra[0].b[0:1]: got %b", D48);
      errors = errors + 1;
    end
    if (D49 !== 53'b01001100010111110100010100001110100001000100011101001) begin
      $display("FAILED D49.ra[0].b[0:2]: got %b", D49);
      errors = errors + 1;
    end
    if (D50 !== 53'b00110110101111101011010010100010101101011100001111010) begin
      $display("FAILED D50.ra[0].b[2:2]: got %b", D50);
      errors = errors + 1;
    end
    if (D51 !== 53'b01001010011000111110010111100000010101010000100011111) begin
      $display("FAILED D51.ra[0].b[2]: got %b", D51);
      errors = errors + 1;
    end
    if (D52 !== 53'b11111100110101101010000000101001110101000100010100100) begin
      $display("FAILED D52.ra[1:1]: got %b", D52);
      errors = errors + 1;
    end
    if (D53 !== 53'b10000001011101111010101000010100100110000100000001111) begin
      $display("FAILED D53.ra[1]: got %b", D53);
      errors = errors + 1;
    end
    if (D54 !== 53'b00010111011110011010010000000001101101110001000000111) begin
      $display("FAILED D54.ra[1].a[0]: got %b", D54);
      errors = errors + 1;
    end
    if (D55 !== 53'b01111110000010010110100111100001011011000010011110100) begin
      $display("FAILED D55.ra[1].a[1:0]: got %b", D55);
      errors = errors + 1;
    end
    if (D56 !== 53'b10011000110001110100100000111011101101000010110110100) begin
      $display("FAILED D56.ra[1].a[1:1]: got %b", D56);
      errors = errors + 1;
    end
    if (D57 !== 53'b11110101001001100000101001010111111001100001110000110) begin
      $display("FAILED D57.ra[1].b[1:2]: got %b", D57);
      errors = errors + 1;
    end
    if (D58 !== 53'b00000000110100110100010010000111000111001111110011001) begin
      $display("FAILED D58.ra[1].b[1]: got %b", D58);
      errors = errors + 1;
    end
    if (D59 !== 53'b00100000000000111010011000001100001110000110010001111) begin
      $display("FAILED D59.ra[1].b[2]: got %b", D59);
      errors = errors + 1;
    end
    if (D60 !== 53'b01001111101110100010100010101001011000101100110111010) begin
      $display("FAILED D60.s: got %b", D60);
      errors = errors + 1;
    end
    if (D61 !== 53'b10100101110011111100001100010101000011111110100011001) begin
      $display("FAILED D61.s.a: got %b", D61);
      errors = errors + 1;
    end
    if (D62 !== 53'b01010111010111010101111101110110000010011001100100010) begin
      $display("FAILED D62.s.a[0]: got %b", D62);
      errors = errors + 1;
    end
    if (D63 !== 53'b01111110011111001100000010011010111110110000000000110) begin
      $display("FAILED D63.s.a[1:1]: got %b", D63);
      errors = errors + 1;
    end
    if (D64 !== 53'b10010000100011100110011100000001010110110010111111111) begin
      $display("FAILED D64.s.b[0:2]: got %b", D64);
      errors = errors + 1;
    end
    if (D65 !== 53'b00010011111110010001010100100110101011010100111011101) begin
      $display("FAILED D65.s.b[1:1]: got %b", D65);
      errors = errors + 1;
    end
    if (D66 !== 53'b11100110000000001111111001101100110001111000011010101) begin
      $display("FAILED D66.s.b[1:2]: got %b", D66);
      errors = errors + 1;
    end
    if (D67 !== 53'b01111001111101010110111010000000011101101000001100000) begin
      $display("FAILED D67.s.b[1]: got %b", D67);
      errors = errors + 1;
    end
    if (D68 !== 53'b11101111100101100000001001100100101101011001111110101) begin
      $display("FAILED D68.w: got %b", D68);
      errors = errors + 1;
    end
    if (D69 !== 53'b00111011100101111000101110011001010110100001001100100) begin
      $display("FAILED D69.w[0:0]: got %b", D69);
      errors = errors + 1;
    end
    if (D70 !== 53'b10101111001000100110011000010111100100101010101101100) begin
      $display("FAILED D70.w[0:1]: got %b", D70);
      errors = errors + 1;
    end
    if (D71 !== 53'b11011110111111010110101010111101001101010110110000101) begin
      $display("FAILED D71.w[0:2]: got %b", D71);
      errors = errors + 1;
    end
    if (D72 !== 53'b11110100101001010111110110110100011000001101110001100) begin
      $display("FAILED D72.w[0]: got %b", D72);
      errors = errors + 1;
    end
    if (D73 !== 53'b10100011001111011101100000111100111100000010000110001) begin
      $display("FAILED D73.w[1:1]: got %b", D73);
      errors = errors + 1;
    end
    if (D74 !== 53'b01010011100101010001000001010000110011011111001101111) begin
      $display("FAILED D74.w[1:2]: got %b", D74);
      errors = errors + 1;
    end
    if (D75 !== 53'b10001111000001101110101010100100001101011011011111110) begin
      $display("FAILED D75.w[1]: got %b", D75);
      errors = errors + 1;
    end
    if (D76 !== 53'b10100000001010011101010101010001100011000001111001110) begin
      $display("FAILED D76.w[2:3]: got %b", D76);
      errors = errors + 1;
    end
    if (D77 !== 53'b11100010100001101100101111001010101010001000100010101) begin
      $display("FAILED D77.w[2]: got %b", D77);
      errors = errors + 1;
    end
    if (D78 !== 53'b00001001011001010011100000000100011111100001010010100) begin
      $display("FAILED D78.w[3:3]: got %b", D78);
      errors = errors + 1;
    end
    if (D79 !== 53'b00001100110111011000000000100110100110101000100111011) begin
      $display("FAILED D79.w[3]: got %b", D79);
      errors = errors + 1;
    end
    if (errors == 0) $display("PASSED");
  end
endmodule
