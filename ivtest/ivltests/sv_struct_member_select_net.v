// Copyright (c) 2026 Stephen Williams (steve@icarus.com)
// SPDX-License-Identifier: GPL-2.0-or-later
// Continuous assignments to selects of members of a packed struct net.
// Expected values were computed independently from the declared ranges
// (IEEE 1800-2017 7.2.1, 7.4.1, 11.5.1), not by reading selects back.

module test;
  typedef struct packed { logic [1:0] a; logic [0:2] b; } in_t;
  typedef struct packed { logic [3:0] hi; logic [0:3] w; logic [-1:-4] n; logic [1:0][0:2] pa; logic [0:1][2:0] qa; in_t s; in_t [1:0] ar; in_t [0:1] ra; logic [3:0] lo; } p_t;
  integer errors = 0;
  wire p_t D0;
  assign D0.ar[0:0] = 5'b00111;
  wire p_t D1;
  assign D1.ar[0].a[0] = 1'b0;
  wire p_t D2;
  assign D2.ar[0].a[1 -: 2] = 2'b11;
  wire p_t D3;
  assign D3.ar[0].b[0:0] = 1'b1;
  wire p_t D4;
  assign D4.ar[0].b[0:1] = 2'b11;
  wire p_t D5;
  assign D5.ar[0].b[1:1] = 1'b0;
  wire p_t D6;
  assign D6.ar[0].b[2 -: 1] = 1'b1;
  wire p_t D7;
  assign D7.ar[1 -: 2] = 10'b0111100100;
  wire p_t D8;
  assign D8.ar[1] = 5'b00100;
  wire p_t D9;
  assign D9.ar[1].a = 2'b10;
  wire p_t D10;
  assign D10.ar[1].a[0 +: 1] = 1'b1;
  wire p_t D11;
  assign D11.ar[1].a[1 +: 1] = 1'b1;
  wire p_t D12;
  assign D12.ar[1].a[1 -: 1] = 1'b1;
  wire p_t D13;
  assign D13.ar[1].a[1:0] = 2'b00;
  wire p_t D14;
  assign D14.ar[1].b[2 -: 1] = 1'b1;
  wire p_t D15;
  assign D15.hi[0 +: 3] = 3'b001;
  wire p_t D16;
  assign D16.hi[0 -: 1] = 1'b0;
  wire p_t D17;
  assign D17.hi[1 +: 2] = 2'b11;
  wire p_t D18;
  assign D18.hi[1:1] = 1'b0;
  wire p_t D19;
  assign D19.hi[2 -: 1] = 1'b1;
  wire p_t D20;
  assign D20.hi[2 -: 3] = 3'b110;
  wire p_t D21;
  assign D21.hi[3:0] = 4'b0011;
  wire p_t D22;
  assign D22.lo = 4'b0001;
  wire p_t D23;
  assign D23.lo[0 -: 1] = 1'b0;
  wire p_t D24;
  assign D24.lo[1 +: 2] = 2'b01;
  wire p_t D25;
  assign D25.lo[2 +: 1] = 1'b1;
  wire p_t D26;
  assign D26.lo[2:1] = 2'b01;
  wire p_t D27;
  assign D27.lo[2] = 1'b1;
  wire p_t D28;
  assign D28.n = 4'b1111;
  wire p_t D29;
  assign D29.n[-1 +: 1] = 1'b1;
  wire p_t D30;
  assign D30.n[-1 -: 3] = 3'b011;
  wire p_t D31;
  assign D31.n[-1:-1] = 1'b1;
  wire p_t D32;
  assign D32.n[-1] = 1'b0;
  wire p_t D33;
  assign D33.n[-2 -: 1] = 1'b1;
  wire p_t D34;
  assign D34.n[-2:-2] = 1'b1;
  wire p_t D35;
  assign D35.n[-3 +: 2] = 2'b00;
  wire p_t D36;
  assign D36.n[-3 +: 3] = 3'b111;
  wire p_t D37;
  assign D37.n[-3 -: 1] = 1'b0;
  wire p_t D38;
  assign D38.n[-3:-3] = 1'b1;
  wire p_t D39;
  assign D39.n[-4 +: 4] = 4'b1011;
  wire p_t D40;
  assign D40.pa[0 +: 1] = 3'b111;
  wire p_t D41;
  assign D41.pa[0 +: 2] = 6'b100110;
  wire p_t D42;
  assign D42.pa[0][0:1] = 2'b10;
  wire p_t D43;
  assign D43.pa[0][0:2] = 3'b001;
  wire p_t D44;
  assign D44.pa[0][1:2] = 2'b00;
  wire p_t D45;
  assign D45.pa[1 +: 1] = 3'b111;
  wire p_t D46;
  assign D46.pa[1][0:1] = 2'b00;
  wire p_t D47;
  assign D47.pa[1][1:1] = 1'b0;
  wire p_t D48;
  assign D48.pa[1][2 -: 3] = 3'b000;
  wire p_t D49;
  assign D49.qa = 6'b110001;
  wire p_t D50;
  assign D50.qa[0 +: 1] = 3'b110;
  wire p_t D51;
  assign D51.qa[0][0 +: 1] = 1'b0;
  wire p_t D52;
  assign D52.qa[0][0 +: 2] = 2'b01;
  wire p_t D53;
  assign D53.qa[0][1 +: 2] = 2'b11;
  wire p_t D54;
  assign D54.qa[0][1 -: 1] = 1'b0;
  wire p_t D55;
  assign D55.qa[0][2 +: 1] = 1'b1;
  wire p_t D56;
  assign D56.qa[0][2 -: 1] = 1'b1;
  wire p_t D57;
  assign D57.qa[0][2 -: 2] = 2'b10;
  wire p_t D58;
  assign D58.qa[0][2] = 1'b0;
  wire p_t D59;
  assign D59.qa[1 -: 1] = 3'b111;
  wire p_t D60;
  assign D60.qa[1:1] = 3'b010;
  wire p_t D61;
  assign D61.qa[1][0 +: 3] = 3'b000;
  wire p_t D62;
  assign D62.qa[1][0 -: 1] = 1'b0;
  wire p_t D63;
  assign D63.qa[1][0:0] = 1'b0;
  wire p_t D64;
  assign D64.qa[1][1 -: 1] = 1'b1;
  wire p_t D65;
  assign D65.qa[1][1:0] = 2'b11;
  wire p_t D66;
  assign D66.qa[1][1:1] = 1'b0;
  wire p_t D67;
  assign D67.qa[1][2 +: 1] = 1'b1;
  wire p_t D68;
  assign D68.qa[1][2 -: 1] = 1'b0;
  wire p_t D69;
  assign D69.qa[1][2:2] = 1'b0;
  wire p_t D70;
  assign D70.qa[1][2] = 1'b1;
  wire p_t D71;
  assign D71.ra[0].a = 2'b11;
  wire p_t D72;
  assign D72.ra[0].a[0 -: 1] = 1'b1;
  wire p_t D73;
  assign D73.ra[0].a[1:1] = 1'b0;
  wire p_t D74;
  assign D74.ra[0].b = 3'b100;
  wire p_t D75;
  assign D75.ra[0].b[0:1] = 2'b00;
  wire p_t D76;
  assign D76.ra[0].b[1:2] = 2'b00;
  wire p_t D77;
  assign D77.ra[0].b[2 -: 2] = 2'b01;
  wire p_t D78;
  assign D78.ra[0].b[2] = 1'b0;
  wire p_t D79;
  assign D79.ra[1].a = 2'b11;
  wire p_t D80;
  assign D80.ra[1].a[0] = 1'b1;
  wire p_t D81;
  assign D81.ra[1].a[1:0] = 2'b11;
  wire p_t D82;
  assign D82.ra[1].b = 3'b010;
  wire p_t D83;
  assign D83.ra[1].b[0 +: 2] = 2'b00;
  wire p_t D84;
  assign D84.ra[1].b[0] = 1'b1;
  wire p_t D85;
  assign D85.ra[1].b[1:1] = 1'b0;
  wire p_t D86;
  assign D86.ra[1].b[2 -: 2] = 2'b00;
  wire p_t D87;
  assign D87.ra[1].b[2 -: 3] = 3'b001;
  wire p_t D88;
  assign D88.s = 5'b00100;
  wire p_t D89;
  assign D89.s.b[0 +: 1] = 1'b1;
  wire p_t D90;
  assign D90.s.b[1] = 1'b1;
  wire p_t D91;
  assign D91.s.b[2 +: 1] = 1'b1;
  wire p_t D92;
  assign D92.s.b[2] = 1'b0;
  wire p_t D93;
  assign D93.w[0 +: 1] = 1'b1;
  wire p_t D94;
  assign D94.w[0:2] = 3'b010;
  wire p_t D95;
  assign D95.w[0:3] = 4'b1000;
  wire p_t D96;
  assign D96.w[1 -: 2] = 2'b10;
  wire p_t D97;
  assign D97.w[1:1] = 1'b0;
  wire p_t D98;
  assign D98.w[2 +: 1] = 1'b1;
  wire p_t D99;
  assign D99.w[3 +: 1] = 1'b1;
  initial begin
    #1;
    if (D0 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz00111zzzzzzzzzzzzzz) begin
      $display("FAILED D0.ar[0:0]: got %b", D0);
      errors = errors + 1;
    end
    if (D1 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzz) begin
      $display("FAILED D1.ar[0].a[0]: got %b", D1);
      errors = errors + 1;
    end
    if (D2 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz11zzzzzzzzzzzzzzzzz) begin
      $display("FAILED D2.ar[0].a[1 -: 2]: got %b", D2);
      errors = errors + 1;
    end
    if (D3 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzz) begin
      $display("FAILED D3.ar[0].b[0:0]: got %b", D3);
      errors = errors + 1;
    end
    if (D4 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz11zzzzzzzzzzzzzzz) begin
      $display("FAILED D4.ar[0].b[0:1]: got %b", D4);
      errors = errors + 1;
    end
    if (D5 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzz) begin
      $display("FAILED D5.ar[0].b[1:1]: got %b", D5);
      errors = errors + 1;
    end
    if (D6 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzz) begin
      $display("FAILED D6.ar[0].b[2 -: 1]: got %b", D6);
      errors = errors + 1;
    end
    if (D7 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0111100100zzzzzzzzzzzzzz) begin
      $display("FAILED D7.ar[1 -: 2]: got %b", D7);
      errors = errors + 1;
    end
    if (D8 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzz00100zzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D8.ar[1]: got %b", D8);
      errors = errors + 1;
    end
    if (D9 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzz10zzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D9.ar[1].a: got %b", D9);
      errors = errors + 1;
    end
    if (D10 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D10.ar[1].a[0 +: 1]: got %b", D10);
      errors = errors + 1;
    end
    if (D11 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D11.ar[1].a[1 +: 1]: got %b", D11);
      errors = errors + 1;
    end
    if (D12 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D12.ar[1].a[1 -: 1]: got %b", D12);
      errors = errors + 1;
    end
    if (D13 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzz00zzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D13.ar[1].a[1:0]: got %b", D13);
      errors = errors + 1;
    end
    if (D14 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D14.ar[1].b[2 -: 1]: got %b", D14);
      errors = errors + 1;
    end
    if (D15 !== 53'bz001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D15.hi[0 +: 3]: got %b", D15);
      errors = errors + 1;
    end
    if (D16 !== 53'bzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D16.hi[0 -: 1]: got %b", D16);
      errors = errors + 1;
    end
    if (D17 !== 53'bz11zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D17.hi[1 +: 2]: got %b", D17);
      errors = errors + 1;
    end
    if (D18 !== 53'bzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D18.hi[1:1]: got %b", D18);
      errors = errors + 1;
    end
    if (D19 !== 53'bz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D19.hi[2 -: 1]: got %b", D19);
      errors = errors + 1;
    end
    if (D20 !== 53'bz110zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D20.hi[2 -: 3]: got %b", D20);
      errors = errors + 1;
    end
    if (D21 !== 53'b0011zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D21.hi[3:0]: got %b", D21);
      errors = errors + 1;
    end
    if (D22 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0001) begin
      $display("FAILED D22.lo: got %b", D22);
      errors = errors + 1;
    end
    if (D23 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0) begin
      $display("FAILED D23.lo[0 -: 1]: got %b", D23);
      errors = errors + 1;
    end
    if (D24 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz01z) begin
      $display("FAILED D24.lo[1 +: 2]: got %b", D24);
      errors = errors + 1;
    end
    if (D25 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zz) begin
      $display("FAILED D25.lo[2 +: 1]: got %b", D25);
      errors = errors + 1;
    end
    if (D26 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz01z) begin
      $display("FAILED D26.lo[2:1]: got %b", D26);
      errors = errors + 1;
    end
    if (D27 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zz) begin
      $display("FAILED D27.lo[2]: got %b", D27);
      errors = errors + 1;
    end
    if (D28 !== 53'bzzzzzzzz1111zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D28.n: got %b", D28);
      errors = errors + 1;
    end
    if (D29 !== 53'bzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D29.n[-1 +: 1]: got %b", D29);
      errors = errors + 1;
    end
    if (D30 !== 53'bzzzzzzzz011zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D30.n[-1 -: 3]: got %b", D30);
      errors = errors + 1;
    end
    if (D31 !== 53'bzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D31.n[-1:-1]: got %b", D31);
      errors = errors + 1;
    end
    if (D32 !== 53'bzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D32.n[-1]: got %b", D32);
      errors = errors + 1;
    end
    if (D33 !== 53'bzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D33.n[-2 -: 1]: got %b", D33);
      errors = errors + 1;
    end
    if (D34 !== 53'bzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D34.n[-2:-2]: got %b", D34);
      errors = errors + 1;
    end
    if (D35 !== 53'bzzzzzzzzz00zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D35.n[-3 +: 2]: got %b", D35);
      errors = errors + 1;
    end
    if (D36 !== 53'bzzzzzzzz111zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D36.n[-3 +: 3]: got %b", D36);
      errors = errors + 1;
    end
    if (D37 !== 53'bzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D37.n[-3 -: 1]: got %b", D37);
      errors = errors + 1;
    end
    if (D38 !== 53'bzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D38.n[-3:-3]: got %b", D38);
      errors = errors + 1;
    end
    if (D39 !== 53'bzzzzzzzz1011zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D39.n[-4 +: 4]: got %b", D39);
      errors = errors + 1;
    end
    if (D40 !== 53'bzzzzzzzzzzzzzzz111zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D40.pa[0 +: 1]: got %b", D40);
      errors = errors + 1;
    end
    if (D41 !== 53'bzzzzzzzzzzzz100110zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D41.pa[0 +: 2]: got %b", D41);
      errors = errors + 1;
    end
    if (D42 !== 53'bzzzzzzzzzzzzzzz10zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D42.pa[0][0:1]: got %b", D42);
      errors = errors + 1;
    end
    if (D43 !== 53'bzzzzzzzzzzzzzzz001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D43.pa[0][0:2]: got %b", D43);
      errors = errors + 1;
    end
    if (D44 !== 53'bzzzzzzzzzzzzzzzz00zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D44.pa[0][1:2]: got %b", D44);
      errors = errors + 1;
    end
    if (D45 !== 53'bzzzzzzzzzzzz111zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D45.pa[1 +: 1]: got %b", D45);
      errors = errors + 1;
    end
    if (D46 !== 53'bzzzzzzzzzzzz00zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D46.pa[1][0:1]: got %b", D46);
      errors = errors + 1;
    end
    if (D47 !== 53'bzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D47.pa[1][1:1]: got %b", D47);
      errors = errors + 1;
    end
    if (D48 !== 53'bzzzzzzzzzzzz000zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D48.pa[1][2 -: 3]: got %b", D48);
      errors = errors + 1;
    end
    if (D49 !== 53'bzzzzzzzzzzzzzzzzzz110001zzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D49.qa: got %b", D49);
      errors = errors + 1;
    end
    if (D50 !== 53'bzzzzzzzzzzzzzzzzzz110zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D50.qa[0 +: 1]: got %b", D50);
      errors = errors + 1;
    end
    if (D51 !== 53'bzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D51.qa[0][0 +: 1]: got %b", D51);
      errors = errors + 1;
    end
    if (D52 !== 53'bzzzzzzzzzzzzzzzzzzz01zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D52.qa[0][0 +: 2]: got %b", D52);
      errors = errors + 1;
    end
    if (D53 !== 53'bzzzzzzzzzzzzzzzzzz11zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D53.qa[0][1 +: 2]: got %b", D53);
      errors = errors + 1;
    end
    if (D54 !== 53'bzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D54.qa[0][1 -: 1]: got %b", D54);
      errors = errors + 1;
    end
    if (D55 !== 53'bzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D55.qa[0][2 +: 1]: got %b", D55);
      errors = errors + 1;
    end
    if (D56 !== 53'bzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D56.qa[0][2 -: 1]: got %b", D56);
      errors = errors + 1;
    end
    if (D57 !== 53'bzzzzzzzzzzzzzzzzzz10zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D57.qa[0][2 -: 2]: got %b", D57);
      errors = errors + 1;
    end
    if (D58 !== 53'bzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D58.qa[0][2]: got %b", D58);
      errors = errors + 1;
    end
    if (D59 !== 53'bzzzzzzzzzzzzzzzzzzzzz111zzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D59.qa[1 -: 1]: got %b", D59);
      errors = errors + 1;
    end
    if (D60 !== 53'bzzzzzzzzzzzzzzzzzzzzz010zzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D60.qa[1:1]: got %b", D60);
      errors = errors + 1;
    end
    if (D61 !== 53'bzzzzzzzzzzzzzzzzzzzzz000zzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D61.qa[1][0 +: 3]: got %b", D61);
      errors = errors + 1;
    end
    if (D62 !== 53'bzzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D62.qa[1][0 -: 1]: got %b", D62);
      errors = errors + 1;
    end
    if (D63 !== 53'bzzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D63.qa[1][0:0]: got %b", D63);
      errors = errors + 1;
    end
    if (D64 !== 53'bzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D64.qa[1][1 -: 1]: got %b", D64);
      errors = errors + 1;
    end
    if (D65 !== 53'bzzzzzzzzzzzzzzzzzzzzzz11zzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D65.qa[1][1:0]: got %b", D65);
      errors = errors + 1;
    end
    if (D66 !== 53'bzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D66.qa[1][1:1]: got %b", D66);
      errors = errors + 1;
    end
    if (D67 !== 53'bzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D67.qa[1][2 +: 1]: got %b", D67);
      errors = errors + 1;
    end
    if (D68 !== 53'bzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D68.qa[1][2 -: 1]: got %b", D68);
      errors = errors + 1;
    end
    if (D69 !== 53'bzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D69.qa[1][2:2]: got %b", D69);
      errors = errors + 1;
    end
    if (D70 !== 53'bzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D70.qa[1][2]: got %b", D70);
      errors = errors + 1;
    end
    if (D71 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz11zzzzzzzzzzzz) begin
      $display("FAILED D71.ra[0].a: got %b", D71);
      errors = errors + 1;
    end
    if (D72 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzz) begin
      $display("FAILED D72.ra[0].a[0 -: 1]: got %b", D72);
      errors = errors + 1;
    end
    if (D73 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzz) begin
      $display("FAILED D73.ra[0].a[1:1]: got %b", D73);
      errors = errors + 1;
    end
    if (D74 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz100zzzzzzzzz) begin
      $display("FAILED D74.ra[0].b: got %b", D74);
      errors = errors + 1;
    end
    if (D75 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz00zzzzzzzzzz) begin
      $display("FAILED D75.ra[0].b[0:1]: got %b", D75);
      errors = errors + 1;
    end
    if (D76 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz00zzzzzzzzz) begin
      $display("FAILED D76.ra[0].b[1:2]: got %b", D76);
      errors = errors + 1;
    end
    if (D77 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz01zzzzzzzzz) begin
      $display("FAILED D77.ra[0].b[2 -: 2]: got %b", D77);
      errors = errors + 1;
    end
    if (D78 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzz) begin
      $display("FAILED D78.ra[0].b[2]: got %b", D78);
      errors = errors + 1;
    end
    if (D79 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz11zzzzzzz) begin
      $display("FAILED D79.ra[1].a: got %b", D79);
      errors = errors + 1;
    end
    if (D80 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzz) begin
      $display("FAILED D80.ra[1].a[0]: got %b", D80);
      errors = errors + 1;
    end
    if (D81 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz11zzzzzzz) begin
      $display("FAILED D81.ra[1].a[1:0]: got %b", D81);
      errors = errors + 1;
    end
    if (D82 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz010zzzz) begin
      $display("FAILED D82.ra[1].b: got %b", D82);
      errors = errors + 1;
    end
    if (D83 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz00zzzzz) begin
      $display("FAILED D83.ra[1].b[0 +: 2]: got %b", D83);
      errors = errors + 1;
    end
    if (D84 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzz) begin
      $display("FAILED D84.ra[1].b[0]: got %b", D84);
      errors = errors + 1;
    end
    if (D85 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz0zzzzz) begin
      $display("FAILED D85.ra[1].b[1:1]: got %b", D85);
      errors = errors + 1;
    end
    if (D86 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz00zzzz) begin
      $display("FAILED D86.ra[1].b[2 -: 2]: got %b", D86);
      errors = errors + 1;
    end
    if (D87 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz001zzzz) begin
      $display("FAILED D87.ra[1].b[2 -: 3]: got %b", D87);
      errors = errors + 1;
    end
    if (D88 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzz00100zzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D88.s: got %b", D88);
      errors = errors + 1;
    end
    if (D89 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D89.s.b[0 +: 1]: got %b", D89);
      errors = errors + 1;
    end
    if (D90 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D90.s.b[1]: got %b", D90);
      errors = errors + 1;
    end
    if (D91 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D91.s.b[2 +: 1]: got %b", D91);
      errors = errors + 1;
    end
    if (D92 !== 53'bzzzzzzzzzzzzzzzzzzzzzzzzzzzz0zzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D92.s.b[2]: got %b", D92);
      errors = errors + 1;
    end
    if (D93 !== 53'bzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D93.w[0 +: 1]: got %b", D93);
      errors = errors + 1;
    end
    if (D94 !== 53'bzzzz010zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D94.w[0:2]: got %b", D94);
      errors = errors + 1;
    end
    if (D95 !== 53'bzzzz1000zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D95.w[0:3]: got %b", D95);
      errors = errors + 1;
    end
    if (D96 !== 53'bzzzz10zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D96.w[1 -: 2]: got %b", D96);
      errors = errors + 1;
    end
    if (D97 !== 53'bzzzzz0zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D97.w[1:1]: got %b", D97);
      errors = errors + 1;
    end
    if (D98 !== 53'bzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D98.w[2 +: 1]: got %b", D98);
      errors = errors + 1;
    end
    if (D99 !== 53'bzzzzzzz1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz) begin
      $display("FAILED D99.w[3 +: 1]: got %b", D99);
      errors = errors + 1;
    end
    if (errors == 0) $display("PASSED");
  end
endmodule
