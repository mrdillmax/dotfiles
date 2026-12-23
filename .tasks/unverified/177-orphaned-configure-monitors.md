# Decide the fate of the orphaned configure_monitors (lib/monitors.sh)

Task 170 removed the unreachable settings menu arm, whose monitors item
was configure_monitors' last textual caller. configure_monitors
(lib/monitors.sh:367, ~85 lines incl. its comment) now has ZERO callers
repo-wide (grep-verified 2026-12-19) and zero test references. Its
stated rationale is stale: task 170's spec said "keep configure_monitors
(121's row reuses it)", but since task 164 (92c0251, 2026-12-18) the
control center's Monitor layout row runs the rofi-native
dotfiles-monitor-layout.sh, which reuses only the TTY-free functions
(detect_monitors, build_layout, render_monitors, write_repo_monitors),
never configure_monitors itself.

The user rule from 132 was "keep configure_monitors and every script
still used elsewhere" — the "still used elsewhere" criterion no longer
holds. Decide: delete configure_monitors (the repo's pattern for
orphaned code: 131, 132), or keep it as a terminal fallback?

Same-decision residue from 170's Standards review (fold in here):

- lib/dock.sh read_dock_layout (:23) and write_dock_layout (:39) lost
  their only caller (configure_dock_layout) with 170 and now have zero
  callers repo-wide (install_dock_conf survives via lib/monitors.sh:339).
  Delete them together with configure_monitors' verdict, or keep?
- lib/monitors.sh:361 comment ("The installer's terminal flow ... Keep
  the two menus in step") is stale once the menu entry is gone: reword
  or delete it together with the function's fate.

- [ ] Grep repo-wide for configure_monitors callers (baseline: zero
      besides the definition and comments).
- [ ] If deletion: remove configure_monitors and its comment block; keep
      the TTY-free functions dotfiles-monitor-layout.sh sources; check
      lib/monitors.sh's remaining functions still have callers.
- [ ] Decide read_dock_layout/write_dock_layout (lib/dock.sh) and the
      lib/monitors.sh:361 comment with the same verdict pattern.
- [ ] make lint + ./tests/run.sh; code-review; commit; move to
      unverified.

---
date: 2026-12-19
commit: `fbf01b5`
files: `lib/dock.sh lib/monitors.sh modules/control-center/.local/bin/dotfiles-monitor-layout.sh`
check: Dead-code deletion, no live behavior change: after ./install.sh confirm the control center's Monitor layout entry still applies and auto-restores a layout, and install.sh --dry-run completes without errors.
notes: Verdict: DELETE. Evidence: configure_monitors zero callers repo-wide (grep 2026-12-19, only definition lib/monitors.sh:367 + historical comments); repo orphan pattern is deletion (131, 132); 132's keep-rule criterion 'still used elsewhere' no longer holds; sole monitor-layout entry is rofi-native dotfiles-monitor-layout.sh (task 164) which reuses TTY-free fns only; installer menu arm gone since 170. Same verdict for lib/dock.sh: read_dock_layout (:23) + write_dock_layout (:39) zero callers since 170 removed configure_dock_layout -> delete; that orphans dock_layout_valid (:10) + DOCK_LAYOUTS (:8) (only callers were the two) -> delete too. Keep repo_dock_conf + install_dock_conf (install_dock_conf called by render_monitors lib/monitors.sh:339). Keep lib/monitors.sh:362-366 comment? No - delete with function. Other fns all have callers: commit_layout<-monitor-layout.sh:167, build_layout<-monitor-layout.sh:141/154/157 (reads global rows set by caller; tests/monitors.sh:200 sets it), render_monitors<-install.sh:541, detect_gpu_profile<-install.sh:157. dotfiles-control-center:1829 comment is historical (past tense) - keep. Tests: no test references configure_monitors/dock fns (tests/monitors.sh, split-monitor.sh source lib but don't touch them).
  Review results: Standards 0 hard violations, 4 judgement calls - fixed the stale rationale comment (dotfiles-monitor-layout.sh:65 now says 'the installer's TUI toolkit (gum/whiptail) needs a TTY...' without the deleted flow); kept past-tense history refs (monitor-layout.sh:12, control-center:1829) and the pre-existing implicit-global rows smell (documented via SC2154 directive + tests/monitors.sh:199). Spec review: 0 missing/partial, 0 scope-creep, 0 wrong; the 3 unrequested additions (dock.sh header reword, comment scrubs, SC2154 directive) verified as legitimate cleanup required by lint/checklist. Post-review lint ok; tests: monitor pattern 75/75, control-center 156/156 (re-run after final comment edit).
