# Concatenated port members: merge decision and native regression record

## Decision and conflict resolution

MERGE upstream `c207948c3cb73b530869d2cf42c8dd5375bc7735` into master,
retaining all four upstream commits, including the helper extraction and tests.
Neither upstream work nor the fork's fix is abandoned.

The conflict in `elaborate.cc` is resolved by keeping upstream's loop over
all elaborated port members and instances. The extracted
`coerce_port_direction` helper uses the fork's
`drivers_present_across_placeholders` and
`has_floating_input_across_placeholders` checks rather than inspecting only
one nexus. This preserves coercion through the fork's deferred inout
interconnect placeholders, now for every concatenated member.

Upstream's unconnected-drive handling applies pulls to every input member
in every instance, does not pull output members, and emits at most one
dangling-input warning per port. Default connections and wildcard errors
remain in their existing order.

The three upstream regression cases are retained unchanged. Added
`port_concat_interconnect` combines later-member input and output coercion
with inout pads under `-ginterconnect`, checking exact four-state results
and the receiving pad's value. It passed alongside the existing
`interconnect_inout_coerce` regression.

## Native validation

Validated source/test index tree before this documentation:
`e06a3677ee38956983462f8d78fc0c04588ad408`.
A tracked-file snapshot, without the checkout's stale build outputs, was
built and installed under the host-supplied TMPDIR:

`/mnt/2a6ff798-a964-4a91-b131-e34fd4ca66ed/vibeic-cron/tmp-0530/iverilog-c207948.oxjCco`

All build and test processes ran at nice 10; builds used at most four jobs,
and installed regressions ran serially. Commands:

```sh
autoconf
./configure --prefix="$PWD/install" --enable-libvvp --enable-libveriuser
make -j4 check
make -j4 install
# With install/bin first in PATH and install/lib in LD_LIBRARY_PATH:
make -j1 check-installed
sh vibeic-tests/libvvp_embed_smoke.sh "$PWD/install"
```

Every command completed successfully. Results:

- Legacy VVP: Total=3066, Passed=3061, Failed=0, Not Implemented=2,
  Expected Fail=3.
- Python VVP: Ran 1311, Failed 0.
- VPI: Total=90, Passed=90, Failed=0, Not Implemented=0.
- FST: PASS: FST enum tables, type associations, and numeric waveforms.
- libvvp embedding: LIBVVP_SMOKE r=42; PASS.

No unexpected regression failures were observed. No release-scope entries,
assertions, thresholds, or existing goldens were removed or relaxed.
No fleet rebuild, Nix store output replacement, or complete tool qualification
was performed.

## Log integrity

SHA-256 digests of logs in the snapshot directory:

```text
b8229b6955e6ce8489e0c44ea6f243a913e7ffa2ff39e4370f99f4d4b54562d6  build.log
3d4bc7535c83142d682c0c7f5f7f194dabefff8f798ab2cd5cea248b7a36aa4c  regression.log
```
