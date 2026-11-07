# PR #13 review fixes

All four reported findings are fixed. This branch supersedes #13 and contains its commits through `5e312fdf0169224d3b676c30d6d245abaa769e39`.

Base is `e8e8587d66ca9160078835c7bca84305cec7c87b`. The measured source commit is `ffa983dcac6e2dbb4b6a4188f9f89c96437f600d`. The following commit adds evidence only.

## Changes and reproductions

| Finding | Fix | Regression |
| --- | --- | --- |
| PART_PV partial-update abort | Send the actual partial base through the existing vec8 filter. Keep the vector width check and check the update range. | `part_pv_strength_update` checks X, 0, 1, Z, force, update, and release. |
| Ordinary assignment inherits weak strength | Apply the existing BUFZ assignment driver after selections, truncations, and concatenations, including optimized one-element forms. Transparent connections retain their strength-aware path. | `continuous_select_strength` and its interconnect variant check default and explicit drive strengths with opposing pullups. |
| Dormant tri0/tri1 output becomes strong | Put the implicit pull in the native net resolver after the module path, as for driven pull nets. | `specify_dormant_pull` checks both pull strengths and opposing strong drivers. |
| Singleton COND loses bit identity | Keep the selected expression instead of collapsing it into a bare singleton signal. | `sdf_cond_single_bit` checks C[0], C[3], compound selection, bare singleton controls, out-of-range selection, and exact 107/209 ps events. |

All five new Python entries fail on the original `5e312fdf` tools. The original native result is `Ran 5, Failed 5` in [original-new-tests.log](original-new-tests.log). The fixed tools pass all five entries in the full suite.

The parent reran the original review probes on base, original head, and fixed tools. The fixed tools produce `survived y=xz`, `selected=0/St0`, `Y=Pu1 Z=Pu0`, `Y=0/St0 driven=0/St0`, and `EVENT 107 1` followed by `EVENT 209 0`. The unchanged classic `pr1609611` also passes. [reproductions.json](reproductions.json) retains exit codes and output with local path prefixes redacted.

## Full native regression comparison

Both commands ran to completion on each revision's own corpus, using the same host and default runner settings. Base tools and source were reused read-only from the supplied review build. Test work directories were separate. Candidate tools were built with `sh autoconf.sh`, `./configure --prefix=<workspace>/install-head`, `make -j8`, and `make install`. TMPDIR stayed inside the work directory and core dumps were disabled.

| Command from ivtest | Revision | Total | Failures | Not implemented | Expected failures |
| --- | --- | ---: | ---: | ---: | ---: |
| `python3 -u vvp_reg.py` | Base | 1000 | 0 | 18 | 19 |
| `python3 -u vvp_reg.py` | Fixed | 1014 | 0 | 18 | 19 |
| `perl vvp_reg.pl` | Base | 3045 | 0 | 2 | 3 |
| `perl vvp_reg.pl` | Fixed | 3049 | 0 | 2 | 3 |

All four commands exited 0. Classic native passed counts are 3040 and 3044. Its default lists include ivl1, vlg, sv, vhdl, and synth with the runner's native synthesis setting. Expected failures and unimplemented tests retain their native statuses.

Exact base-pass/head-fail sets are `[]` for Python and `[]` for classic. Removed IDs are `[]` in both. [comparison.json](comparison.json), the four `*-ids.tsv` files, and the four full `base/head-python/classic.log` transcripts retain the comparison. Run `python3 evidence/compare_results.py` from the repository root to regenerate it. The script checks each terminal native total before comparing IDs.

All nine tests added by #13 pass in the fixed full Python run. Its SDF vector loads, bidirectional annotation, bit-selected conditions, dormant output paths, and sparse headers remain covered. No image or whole-chip acceptance is claimed.

## Goldens and review

No existing golden was changed by these review fixes. Each of the two new gold files contains one line, `PASSED`, emitted only after the new test's assertions complete.

The four inherited diagnostic changes from #13 remain justified line by line. Waveform lines and assertions are unchanged.

| Existing golden and line | Reason |
| --- | --- |
| `sdf_cond_fallback-vvp-stdout.gold:1` | SDF COND B differs from source V[0]. The selected condition is now comparable, so a mismatch is an error. |
| `sdf_cond_fallback-vvp-stdout.gold:2` | SDF COND D matches neither source C nor V[0]. The later valid COND C remains applicable. |
| `sdf_cond_ifnone-vvp-stdout.gold:2` | SDF COND A matches neither V[0] nor V[1]. The original path delay remains. |
| `sdf_cond_reject-vvp-stdout.gold:5` | Bare SDF COND E differs from source E[0]. The original path delay and event assertions remain. |

Independent source reviews found and resolved the one-element concatenation omission, then found no unresolved issue in the final fixes. Model the Domain kept the fixes in the existing driver, resolver, filter, and expression representations. Prove It Works drove the failing original-head tests and native full-suite comparisons. `git diff --check` passed. No test was removed or assertion weakened.

## Scope and next image round

Not run: ASan, Valgrind, a separate VPI regression lane, FPGA or whole-chip flows, PDK builds, Nix builds or GC, image builds, or image publication. The native suites use their existing VPI system modules, which is not a separate VPI regression run.

No measured regression blocks the next image round. This is source and native regression evidence, not image acceptance. New workspace use is below 1 GB, under the 10 GB limit. All build and test processes finished. No production checkout, cache, cron entry, default branch, or original PR branch was changed. No merge was performed.
