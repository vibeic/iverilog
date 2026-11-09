`timescale 1ps/1ps
module selected_cell #(parameter LEFT=5, RIGHT=3)(input A, input [LEFT:RIGHT] DM, output Z);
  buf (Z, A);
  specify
    if (DM[3] == 1'b1 & DM[5] == 1'b0) (A => Z) = (1, 1);
    if (DM[3] == 1'b0 & DM[5] == 1'b1) (A => Z) = (1, 1);
  endspecify
endmodule
module top;
  reg A = 0;
  reg [5:3] DM = 0;
  wire Z;
  wire [3:5] ascending_dm;
  wire ascending_z;
  assign ascending_dm[3]=DM[3], ascending_dm[4]=DM[4], ascending_dm[5]=DM[5];
  selected_cell #(.LEFT(3),.RIGHT(5)) ascending(A, ascending_dm, ascending_z);
  integer events = 0;
  integer ascending_events = 0;
  selected_cell dut(A, DM, Z);
  initial begin
    $sdf_annotate("ivltests/sdf_cond_bitwise_select.sdf", top);
    #10 DM = 3'b001;
    #90 A = 1;
    #100 A = 0;
    #50 DM = 3'b100;
    #50 A = 1;
    #100 A = 0;
    #50;
    if (events != 4) $fatal(1, "FAIL observed %0d events", events);
    if (ascending_events != 4) $fatal(1, "FAIL observed %0d ascending events", ascending_events);
    $display("PASSED");
    $finish;
  end
  always @(ascending_z) if ($time > 50 & ascending_z !== A) $fatal(1,"FAIL ascending value");
  always @(ascending_z) if ($time > 50) begin
    ascending_events = ascending_events + 1;
    case (ascending_events)
      1: if (ascending_z !== 1'b1 || $time != 103) $fatal(1, "FAIL ascending first rise at %0t", $time);
      2: if (ascending_z !== 1'b0 || $time != 205) $fatal(1, "FAIL ascending first fall at %0t", $time);
      3: if (ascending_z !== 1'b1 || $time != 307) $fatal(1, "FAIL ascending second rise at %0t", $time);
      4: if (ascending_z !== 1'b0 || $time != 411) $fatal(1, "FAIL ascending second fall at %0t", $time);
      default: $fatal(1, "FAIL extra ascending event at %0t", $time);
    endcase
  end
  always @(Z) if ($time > 50) begin
    #0;
    if (ascending_z !== Z) $fatal(1,"FAIL ascending delay at %0t",$time);
    events = events + 1;
    case (events)
      1: if (Z !== 1'b1 || $time != 103) $fatal(1, "FAIL first rise at %0t", $time);
      2: if (Z !== 1'b0 || $time != 205) $fatal(1, "FAIL first fall at %0t", $time);
      3: if (Z !== 1'b1 || $time != 307) $fatal(1, "FAIL second rise at %0t", $time);
      4: if (Z !== 1'b0 || $time != 411) $fatal(1, "FAIL second fall at %0t", $time);
      default: $fatal(1, "FAIL extra event at %0t", $time);
    endcase
  end
endmodule
