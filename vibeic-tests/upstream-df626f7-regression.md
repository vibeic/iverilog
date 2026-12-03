# Empty IOPATH values: merge decision and native regression record

## Decision and conflict resolution

MERGE upstream `df626f7be8b8629e27a06c2553637243b33671dc` (PR #1940,
`afdfd8afc` "sdf: preserve module path delays when an IOPATH supplies no
values") into master. Neither the upstream contribution nor fork work is
abandoned.

The conflict in `vpi/sys_sdf.c` arose because the fork had already split the
IOPATH loop into `sdf_path_matches()` and `sdf_put_path_delays()` (shared by
plain IOPATH and COND/CONDELSE annotation, with INCREMENT support). The fork
structure is kept and upstream's fix is moved into `sdf_put_path_delays()`:
when no delay value in the IOPATH is defined, `vpi_put_delays()` is skipped,
so the existing 12 transition delays survive instead of X/Z delays being
regenerated from a short replacement. Because the helper is shared, the guard
also covers COND/CONDELSE paths (exercised by upstream's updated
`sdf_condelse_no_default`) and INCREMENT records, where an empty IOPATH adds
nothing.

Upstream tests (`sdf_iopath_empty`, updated `sdf_condelse_no_default` source
and gold) are retained unchanged.

## Native validation

Built from a clean worktree under the host-supplied TMPDIR at nice 10 with
16 jobs; installed regressions ran serially.

```sh
autoconf
./configure --prefix="$PWD/install" --enable-libvvp --enable-libveriuser
make -j16 && make -j16 install
make -j16 check
# With install/bin first in PATH and install/lib in LD_LIBRARY_PATH:
make -j1 check-installed
sh vibeic-tests/libvvp_embed_smoke.sh "$PWD/install"
```

Every command completed successfully. Results:

- Legacy VVP: Total=3067, Passed=3062, Failed=0, Not Implemented=2,
  Expected Fail=3.
- Python VVP: Ran 1758, Failed 0 (all 94 `sdf_*` cases pass, including
  `sdf_iopath_empty`).
- VPI: Total=90, Passed=90, Failed=0, Not Implemented=0.
- FST: PASS: FST enum tables, type associations, and numeric waveforms.
- libvvp embedding: PASS.

No regression failures were observed. No release-scope entries, assertions,
thresholds, or existing goldens were removed or relaxed.
