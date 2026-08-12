// Package whose body expands a macro defined by an EARLIER file in the same
// -f command file. See sv_package_import_cmdfile_macro_order.v.

package pkg_cmdfile_macro_order;

   parameter integer WIDTH = `SV_PKG_CMDFILE_MACRO_WIDTH;

endpackage
