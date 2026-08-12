// Companion to sv_package_import_macro_order.v, for the -c/-f command file
// path: the macro-safety check that switches the package-before-import
// ordering pass off has to cover the source files a command file contributes,
// not just the ones named directly on the command line.
//
// The command line under test is
//
//     iverilog -g2005-sv -f ivltests/sv_package_import_cmdfile_macro_order.cf \
//                           ivltests/sv_package_import_cmdfile_macro_order.v
//
// with the command file naming
//
//     ivltests/sv_package_import_cmdfile_macro_order_defs.v  (`define only)
//     ivltests/sv_package_import_cmdfile_macro_order_pkg.v   (uses the macro)
//
// Hoisting the package file to the front of the combined source list leaves
// `SV_PKG_CMDFILE_MACRO_WIDTH undefined where the package expands it, and the
// compile dies with "syntax error". Stock Icarus Verilog compiles this, so
// the ordering pass must stand down.

module sv_package_import_cmdfile_macro_order;

   import pkg_cmdfile_macro_order::*;

   initial begin
      if (WIDTH === 32)
	$display("PASSED");
      else
	$display("FAILED -- expected WIDTH 32 from the package, got %0d", WIDTH);
      $finish(0);
   end

endmodule
