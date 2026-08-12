// Check that the package-before-import ordering pass also covers the source
// files contributed by a -c/-f command file.
//
// driver/cfparse.y hands the driver one file name at a time through
// process_file_name(), so an ordering pass that reorders raw argv never sees
// them: the very same importer-before-package pair that compiles when named
// directly on the command line failed when named in a command file.
//
// The command line under test is
//
//     iverilog -g2005-sv -f ivltests/sv_package_import_cmdfile_order.cf \
//                           ivltests/sv_package_import_cmdfile_order.v
//
// with the command file naming
//
//     ivltests/sv_package_import_cmdfile_order_dut.v   (imports the package)
//     ivltests/sv_package_import_cmdfile_order_pkg.v   (declares it)
//
// Package identifiers are resolved while lexing, so unless the driver orders
// the package-declaring file first the compile dies with "syntax error" on
// the `import` line of the DUT.

module sv_package_import_cmdfile_order;

   sv_package_import_cmdfile_order_dut dut ();

endmodule
