# Target Sheet: `tjdevries/diff-therapy.nvim`

## 1. Repository & Upstream Policy

- **Upstream:** `https://github.com/tjdevries/diff-therapy.nvim`
- **Fork:** `https://github.com/offlineartisan/diff-therapy.nvim`
- **Base branch:** `master` (`65f324e763fb8e31336718193a83a1424234264f`)
- **License:** MIT (`LICENSE` at repo root, Copyright (c) 2022 TJ DeVries). All target files (`lua/diff-therapy.lua`, `tests/diff_therapy_spec.lua`) are MIT with no copyleft headers or dependencies.
- **Formatting & conventions:** `stylua.toml` specifies `indent_type = "Spaces"`, `indent_width = 2`, `no_call_parentheses = true`.
- **AI policy / CONTRIBUTING:** None in repository.
- **Open PRs:** None.
- **Tests:** `tests/diff_therapy_spec.lua` (plenary.nvim busted spec).

## 2. Execution Environments & Build Matrix

| Target | Hot-Path Backend | Runtime / Arch | Verification Method |
|---|---|---|---|
| Neovim (Linux x86-64) | LuaJIT 2.1 (`nvim v0.12.6`) | x86-64 Linux (AMD Ryzen 9 7900X3D) | Native run |
| Standalone LuaJIT | LuaJIT 2.1.1795877850 | x86-64 Linux | Native run + FFI parity |
| Neovim (macOS / ARM64 / Windows) | LuaJIT / Lua 5.1 | Not tested on this host | Not tested |

## 3. Configuration Options

`M.get_contents(lines)` takes a single array of buffer lines and has no configuration flags.

## 4. Shipped-Build Impact Truth Table

| File / Function | Callers | Reached in shipped builds? |
|---|---|---|
| `lua/diff-therapy.lua`: `M.get_contents` | `M.start`, `tests/diff_therapy_spec.lua` | Yes (every conflict split) |

## 5. Exactness Contract

- **Regime A (Exact discrete equivalence):** For every input array `lines`, `contents.ours`, `contents.theirs`, and `contents.base` (both `.lines` and `.hunks` tables, including `.mode` and sparse hunk indices) must be identical to unmodified upstream `M.get_contents`.
- **Two references:**
  - Compatibility reference: unmodified `M.get_contents` at `65f324e`.
  - Independent reference: proved Rattle `classify_marker_spec` / `step_state_base` over byte slices.

## 6. Role of Rattle

- x86-64 Linux (`rattle-opt` branch): proves total equivalence (`#![total]`, `0` axioms) between sequential 4-marker classification (`diff_therapy_base::classify_marker_base`) and first-byte dispatched classification (`diff_therapy_opt::classify_marker_opt`), and exports `libdiff_therapy_rattle.so` for LuaJIT FFI parity.
- Upstream PR branch: clean pure-Lua patch in `lua/diff-therapy.lua` + expanded `tests/diff_therapy_spec.lua` with zero Rattle artifacts.
