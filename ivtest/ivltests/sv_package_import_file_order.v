// Check that `import pkg::*` resolves when the package is declared in a
// source file named LATER on the command line.
//
// The driver concatenates every source file, in command-line order, into one
// compilation unit, and package identifiers are resolved while lexing -- the
// lexer only produces a package identifier once the package has been
// registered. So a file that imports a package declared in a later file fails
// to parse ("syntax error / Invalid module item") unless the package-declaring
// files are ordered ahead of the files that only import them. IEEE 1800 makes
// a package declaration visible across the whole compilation unit regardless
// of the order the files were named.
//
// The command line under test is
//
//     iverilog -g2005-sv ivltests/sv_package_import_file_order.v \
//                        ivltests/sv_package_import_file_order_pkg.v
//
// i.e. importer first, package second. assemble_iverilog_cmd() puts the JSON
// "source" LAST, so the accompanying .json deliberately names the *package*
// as "source" and passes THIS file through "iverilog-args". Swapping the two
// would compile even without the ordering fix and would test nothing.

import pkg_file_order::*;

module sv_package_import_file_order;

   initial begin
      if (WIDTH === 16)
	$display("PASSED");
      else
	$display("FAILED -- expected WIDTH 16 from the package, got %0d", WIDTH);
      $finish(0);
   end

endmodule
