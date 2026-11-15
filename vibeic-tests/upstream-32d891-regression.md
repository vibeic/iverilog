# Upstream consolidation regression record

## Decision

MERGE upstream `32d891a854a81ef7859e86827d5de175dfe267dc` into master,
retaining all 15 upstream commits. The parameter-index validation, mixed-driver
compound assignments, scalar/vector VPI metadata, and waveform ranges are wanted.

Conflict resolutions are additive; neither side is abandoned:

- `ivtest/regress-vvp.list`: retain `va_math` and add `vcd_scalar_vector`.
- `vvp/vpi_priv.h`: retain `forced_words_` and add `word_vec`.

The two-state lvalue conversions remain in the common assignment paths after
upstream's assignment refactoring. Array force tracking remains independent of
the new VPI word metadata.

## Native validation

Adopted source tree before adding this record: `d5a3558191c10629f593c7a8c8bea10a154262ed`.
A tracked-file snapshot (without existing build outputs) was built and installed
under the host-supplied TMPDIR. All build/test commands ran at nice 10, with
at most four build jobs; installed regressions ran serially.

Commands (PREFIX is `$TMPDIR/iverilog-adopted-install`):

```sh
autoconf
./configure --prefix="$PREFIX" --enable-libvvp --enable-libveriuser
make -j4 check
make -j4 install
# With PREFIX/bin first in PATH and PREFIX/lib in LD_LIBRARY_PATH:
make -j1 check-installed
sh vibeic-tests/libvvp_embed_smoke.sh "$PREFIX"
```

All commands exited zero. Native regression summaries:

- Legacy VVP: Total=3066, Passed=3061, Failed=0, Not Implemented=2,
  Expected Fail=3.
- Python VVP: Ran 1296, Failed 0.
- VPI: Total=90, Passed=90, Failed=0, Not Implemented=0.
- FST: PASS: FST enum tables, type associations, and numeric waveforms.
- libvvp embedding: LIBVVP_SMOKE r=42; PASS.

The new `sv_mixed_assign3`, `sv_mixed_assign4`, `vcd_scalar_vector`,
`vpi_scalar_vector`, and `vpi_var_array_vector` cases passed, as did
`sv_string_idx`, its two compile-error cases, and retained `va_math`.
No unexpected regression failed; no assertions, thresholds, scope entries,
or existing goldens were changed. No fleet rebuild or complete tool
qualification was performed.

## Host logs

Logs are under the supplied TMPDIR; SHA-256 digests:

- `iverilog-adopted-build.log`: `c10a9cd09b4b2647c964f866b8c5047a3c19145dc4b23009841be9876ef2cfd4`
- `iverilog-adopted-regression.log`: `f7f0c41c9c3f18d643c0237e5ed0fd9afd614dd2848d436c2c02680af592d84c`
- `iverilog-adopted-embedding.log`: `966ffb5aa0c53d1eaf2038c01a92240f5ba60adc468961be270f2fd8ed712d92`
