// Imports a package that the -f command file names AFTER this file.
// See sv_package_import_cmdfile_order.v.

import pkg_cmdfile_order::*;

module sv_package_import_cmdfile_order_dut;

   initial begin
      if (WIDTH === 24)
	$display("PASSED");
      else
	$display("FAILED -- expected WIDTH 24 from the package, got %0d", WIDTH);
      $finish(0);
   end

endmodule
