// Macro definitions consumed by the package declared in
// sv_package_import_macro_order.v. This file declares NO package, so the
// driver's package-before-import ordering pass classifies it as a plain
// source file and would move the package-declaring file ahead of it.
//
// That reordering is only legal if it cannot change which macros are in
// scope. It can: ivlpp preprocesses the whole source list as one stream, so
// hoisting the package file in front of this one leaves `SV_PKG_MACRO_WIDTH
// undefined at the point the package uses it.

`define SV_PKG_MACRO_WIDTH 16
