`timescale 1ps/1ps
module unused_load(input D); endmodule
module data_path(input A, output Y); buf(Y,A); endmodule
module selected_loads(input [127:0] A, output Y);
  unused_load antenna(A[65]);
  data_path path(A[65],Y);
endmodule
module top;
  reg [127:0] A=0;
  wire Y;
  integer antenna_events=0, data_events=0;
  selected_loads dut(A,Y);
  initial begin
    $sdf_annotate("ivltests/interconnect_vector_loads.sdf",dut);
    #100 A[65]=1;
    #100 A[65]=0;
    #100;
    if(antenna_events!=2 || data_events!=2) $fatal(1,"FAIL event counts");
    $display("PASSED"); $finish(0);
  end
  always @(dut.antenna.D) if($time>50) begin
    antenna_events=antenna_events+1;
    if(antenna_events==1 && $time!=103) $fatal(1,"FAIL unused-load rise %0t",$time);
    if(antenna_events==2 && $time!=205) $fatal(1,"FAIL unused-load fall %0t",$time);
  end
  always @(Y) if($time>50) begin
    data_events=data_events+1;
    if(data_events==1 && $time!=120) $fatal(1,"FAIL output rise %0t",$time);
    if(data_events==2 && $time!=228) $fatal(1,"FAIL output fall %0t",$time);
  end
endmodule
