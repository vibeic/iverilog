// Check that the package-before-import ordering pass does NOT reorder a
// package-declaring source file ahead of a file that defines a macro the
// package uses.
//
// The command line under test is
//
//     iverilog -g2005-sv ivltests/sv_package_import_macro_order_defs.v \
//                        ivltests/sv_package_import_macro_order.v
//
// i.e. macro definitions first, package second -- the order stock Icarus
// Verilog requires and accepts. assemble_iverilog_cmd() puts the JSON
// "source" LAST, so the accompanying .json names THIS file as "source" and
// passes the defs file through "iverilog-args".
//
// A driver that hoists every package-declaring file to the front of the
// source list turns this into
//
//     sv_package_import_macro_order.v sv_package_import_macro_order_defs.v
//
// and the compile dies with
//
//     warning: macro SV_PKG_MACRO_WIDTH undefined (and assumed null) ...
//     syntax error
//
// A tool must not reject a design that the stock tool compiles, so the
// ordering pass has to stand down whenever a file it would move past (or the
// file it would move) changes macro state.

package pkg_macro_order;

   parameter integer WIDTH = `SV_PKG_MACRO_WIDTH;

endpackage

module sv_package_import_macro_order;

   import pkg_macro_order::*;

   initial begin
      if (WIDTH === 16)
	$display("PASSED");
      else
	$display("FAILED -- expected WIDTH 16 from the package, got %0d", WIDTH);
      $finish(0);
   end

endmodule
