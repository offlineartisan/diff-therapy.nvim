# Flow Ledger: `tjdevries/diff-therapy.nvim`

## Upstream Audit (Step 1)
- Base commit: `upstream/master` (`65f324e`)
- License: MIT (root `LICENSE`, all source files MIT; permissive only, `rattle-opt` publishable)
- AI policy: none declared
- Open PRs touching target files: none
- Existing test suite: `tests/diff_therapy_spec.lua` (2 tests passing via `plenary.busted`)

## Proved Rattle Kernels (Steps 2-3)
- `//base:diff_therapy_base` (`#![total]`, `proved = True`, 0 axioms):
  - `is_rep7_space_base`, `is_delim_base`, `classify_marker_base`, `step_state_base`
- `//opt:diff_therapy_opt` (`#![total]`, `proved = True`, 0 axioms):
  - `classify_marker_opt` (first-byte dispatch + length gate), `step_state_opt`
  - Proved equivalent to `classify_marker_spec`, `emit_mode_spec`, `next_mode_spec`, `next_hunk_spec`
- Bridge: `//:diff_therapy_bridge` -> `//:libdiff_therapy_rattle.so`
- Planted-bug check (Rattle): changed `line[7] == 32` to `line[7] == 33` in `opt/src/lib.rt` -> rejected by `bazel test //opt:diff_therapy_opt_test`; restored and re-passed.

## Optimization Triage (Step 4)
- **Bucket A (backported to Lua):**
  1. First-byte dispatch (`string.byte(line, 1)` against `<`, `|`, `=`, `>`) + exact prefix/equality checks (`string.sub(line, 1, 8)` / `line == "======="`) replacing 4 Lua pattern `string.find` calls per line.
  2. Local caching of active hunk `.lines` tables and integer array lengths (`ours_n`, `ours_hn`, etc.), replacing 3 `Contents:insert` method calls and 6 `table.insert` calls per non-conflict line.
- **Bucket B (Rattle-only):** machine-verified x86-64 slice bounds elimination.

## Pinned CPU-0 Benchmarks (`taskset -c 0`, AMD Ryzen 9 7900X3D, Linux x86-64)
- Runtime: LuaJIT 2.1.1795877850 (same JIT engine as Neovim v0.12.6), >= 25 interleaved rounds after 5 warm-up rounds.
- `1k_20conflicts` (1,000 lines, 20 diff3 conflicts): upstream `0.248 ms` -> native `0.035 ms` (**6.99x**); `rattle-base` FFI `0.164 ms`, `rattle-opt` FFI `0.176 ms` (per-line Lua->C FFI call overhead dominates single-line calls).
- `50k_500conflicts` (50,000 lines, 500 diff3 conflicts): upstream `15.358 ms` -> native `1.510 ms` (**10.17x**).
- `50k_no_conflicts` (50,000 lines, 0 conflicts): upstream `12.162 ms` -> native `1.533 ms` (**7.93x**).
- Parity: 0 differences across all edge cases (empty file, near-miss markers, malformed marker ordering, empty hunks) and 1k/50k corpora.
