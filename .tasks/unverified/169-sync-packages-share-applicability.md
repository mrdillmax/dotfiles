# sync packages: reuse the catalog applicability check

`sync_packages` (scripts/sync.sh) re-implements the catalog row filter
inline (`default == yes && (host == any || host == detected host)`)
instead of reusing `catalog_applicable` (lib/packages.sh). Task 107
changed the host side in both places in lockstep; the GPU side has
diverged for longer: sync never filters the `gpu` column, so on a host
where a GPU-specific default row does not apply (e.g. an AMD host and an
`nvidia,hybrid` default row) sync reports it as "required but not
installed" while the installer never pre-checks it.

Goal: `./scripts/sync.sh packages` reports exactly the rows the
installer picker considers applicable, and the filter logic lives in one
place.

- [x] Decide the sharing shape: sync.sh sources lib/packages.sh and calls
      catalog_applicable (HOST_NAME/GPU_PROFILE exported), or extract a
      small applicability helper into lib/packages.sh that both consume.
- [x] GPU-specific default rows must not appear in the "required but not
      installed" list on a host their gpu column does not match.
- [x] Pin with a test (stub `pacman -Qq`/`-Qqe`; a fixture catalog with a
      GPU-specific default row; assert the required list).
- [x] Mutation check per tests/AGENTS.md; make lint + matching tests;
      code-review; commit; move to unverified.

---
date: 2026-12-19
commit: `b8361a4`
files: `scripts/sync.sh tests/sync-packages.sh`
check: 1. ./scripts/sync.sh packages: the "Required in packages/catalog.tsv but not installed" list contains only rows applicable to this host (host+gpu columns) — a GPU-specific default row (e.g. nvidia,hybrid) must not appear on a host whose GPU it does not match, and the counts line matches the picker pre-checked defaults.
  2. ./tests/run.sh sync-packages: 9 passed, 0 failed.
notes: Decision (sharing shape): sync.sh sources lib/packages.sh and calls catalog_applicable per row; no helper extraction needed because catalog_applicable is already the single shared filter (ad7c627 added host gating; sync never had the gpu filter). sync resolves HOST_NAME/GPU_PROFILE like install.sh:156-157 (${VAR:-$(detect_host_type/detect_gpu_profile)}) and exports them, since catalog_current_host/gpu read exactly those vars. lib/install.sh does not source lib/packages.sh at top level (only the re-invocation path, lib/install.sh:691), so sync.sh must source it itself; the _DOTFILES_PACKAGES guard makes double-sourcing safe. detect_gpu_profile values: vm/hybrid/nvidia/amd/intel/software (lib/monitors.sh:39). No test existed for scripts/sync.sh; nearest pattern tests/packages.sh (pacman stub, HOST_NAME/GPU_PROFILE exports). Test plan: sync.sh derives DOTFILES_DIR from BASH_SOURCE, so stage a temp tree (cp sync.sh into $work/scripts, symlink $work/lib -> $ROOT/lib, fixture $work/packages/catalog.tsv), pin DOTFILES_SYNC_HOME, stub pacman -Qqe/-Qq; scenarios: desktop+amd (nvidia,hybrid row must be absent from required), desktop+nvidia (same row must be present).
  Implemented: sync.sh sources lib/packages.sh and calls catalog_applicable per row; HOST_NAME/GPU_PROFILE resolved like install.sh:156-157 and exported. New tests/sync-packages.sh: staged tree (copied sync.sh + symlinked lib + fixture catalog), pacman -Qqe/-Qq stub, three scenarios (desktop+amd excludes the nvidia,hybrid row; desktop+nvidia requires it; laptop+amd adds the laptop row). Results: make lint ok; ./tests/run.sh sync-packages packages catalog install-dry-run -> 5 files, 53 passed, 0 failed. Mutation check (Check subagent): reverting the catalog_applicable call to the old host-only filter turns tests/sync-packages.sh red (3 passed, 6 failed; FAIL 'amd host: required-but-missing list is not exactly fx-amd (gpu or host row leaked): fx-amd fx-nvidia' plus summary-line failures in all three scenarios), restored file green (9 passed, 0 failed); restore verified byte-identical (cmp ok, trailing newline intact, no stray files).
  code-review (two subagents, fixed point 44b1d0f): Standards — no hard violations; judgement notes: sync_packages now exports HOST_NAME/GPU_PROFILE as globals (deliberate, catalog_current_host/gpu read them, same contract as install.sh init_setup), and the TSV-parse loop mirrors catalog_default_packages but keeps one pass because it also counts all_count (the filter itself is shared). Spec — no missing/partial/wrong requirements, no scope creep. Committed b8361a4; make check all targets ok.
