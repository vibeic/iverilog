#!/bin/sh
# libvvp embedding smoke test (vibeic fork).
#
# ngspice's d_cosim "ivlng" shim and other hosts load VVP as a shared library
# (configure --enable-libvvp). Upstream CI exercises that build only on macOS,
# so a Linux regression in libvvp would go unnoticed. This test builds a tiny
# C host against the INSTALLED libvvp.h / libvvp.so, runs a compiled design
# through vvp_init()/vvp_run(), and checks the design's $display output and
# exit status. It fails when the install has no libvvp.
#
# usage: vibeic-tests/libvvp_embed_smoke.sh <install-prefix> [suffix]
set -eu
PREFIX=${1:?usage: $0 <install-prefix> [suffix]}
SUFFIX=${2:-}
CC=${CC:-cc}
fail() { echo "FAIL: $*" >&2; exit 1; }

LIB=$(ls "$PREFIX"/lib/libvvp"$SUFFIX".so* "$PREFIX"/lib/libvvp"$SUFFIX".dylib 2>/dev/null | head -n 1 || true)
[ -n "$LIB" ] || fail "no libvvp$SUFFIX shared library under $PREFIX/lib (built without --enable-libvvp?)"
HDR=$(ls "$PREFIX"/include/iverilog"$SUFFIX"/libvvp.h 2>/dev/null | head -n 1 || true)
[ -n "$HDR" ] || fail "no libvvp.h under $PREFIX/include/iverilog$SUFFIX"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

cat > "$WORK/hello.v" <<'V'
module top;
  reg [7:0] r;
  initial begin
    r = 8'd41;
    #1 r = r + 1;
    $display("LIBVVP_SMOKE r=%0d", r);
    $finish;
  end
endmodule
V

cat > "$WORK/host.c" <<'C'
#include <stdio.h>
#include "libvvp.h"
int main(int argc, char **argv)
{
    (void)argc;
    vvp_no_signals();
    vvp_init(NULL, 0, NULL);
    return vvp_run(argv[1]);
}
C

"$PREFIX/bin/iverilog$SUFFIX" -o "$WORK/hello.vvp" "$WORK/hello.v" || fail "iverilog could not compile the smoke design"
$CC -o "$WORK/host" "$WORK/host.c" -I"$(dirname "$HDR")" -L"$(dirname "$LIB")" -lvvp"$SUFFIX" \
    -Wl,-rpath,"$(dirname "$LIB")" || fail "could not link a host program against libvvp"
OUT=$("$WORK/host" "$WORK/hello.vvp") || fail "host exited non-zero: $OUT"
echo "$OUT"
echo "$OUT" | grep -q '^LIBVVP_SMOKE r=42$' || fail "expected 'LIBVVP_SMOKE r=42' from the embedded run"
echo "PASS: libvvp embedding ($LIB)"
