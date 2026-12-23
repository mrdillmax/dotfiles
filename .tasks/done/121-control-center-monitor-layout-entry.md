# Control center: reachable monitor layout entry, docs point at it

The installer's monitor-layout action (`configure_monitors` in lib/monitors.sh)
has had no reachable entry point since the settings submenu was unlinked from
the main menu (commit 24c4324); README.md, README.uk.md and both arch-install
guides still describe it as "menu → Settings → Monitors". Make it reachable
from the rofi control center and fix the docs that name it.

- [x] Investigate before wiring: what `write_repo_monitors` overwrites in
      hosts/<host>/monitors.conf.sh (it regenerates the whole file, so
      hand-written sections like the "No preset" block in
      hosts/desktop/monitors.conf.sh are lost on rewrite), and whether
      `configure_monitors` works when launched from rofi (its diff and
      confirm need a terminal or a non-interactive path — compare how other
      control-center rows use `run_terminal`)
- [x] Hand-written content must survive: mouse-tune.sh silently drops
      hand-written content from the file it rewrites; this entry must not —
      preserve or merge the hand-written parts of monitors.conf.sh, or warn
      and keep them
- [x] Add the entry to the control center, visible on desktop and laptop,
      reusing `configure_monitors`; no new layout-detection code
- [x] Black-screen safety is apply-first: confirming before applying does not
      protect against a black screen. Apply the new layout, save the previous
      hosts/<host>/monitors.conf.sh, then ask the user to keep it; if no
      answer arrives within 15 seconds, restore the previous layout
      automatically (re-render from the saved preset and reload Hyprland).
      The restore must not depend on the user seeing the screen or on the
      terminal staying open: run the watchdog detached from the control
      center and its launching terminal (e.g. setsid or a transient systemd
      user unit); a keep answer cancels the restore. The ask itself may be
      best-effort (rofi or a notification); the timer is the guarantee.
- [x] Point README.md and README.uk.md (the "Settings" bullet) and both
      arch-install guides (the Monitors and Wallpaper steps, docs/arch-install.md
      and docs/arch-install.uk.md) at the control center entries, including
      this one
- [x] tests/control-center.sh: the entry exists on desktop and laptop hosts,
      with a mutation check per tests/AGENTS.md
- [x] make lint + ./tests/run.sh; code-review; commit; move to unverified

---
date: 2026-12-18
commit: `7080dd6`
files: `modules/control-center/home/.local/bin/dotfiles-control-center modules/control-center/home/.local/bin/dotfiles-monitor-layout.sh tests/control-center.sh README.md README.uk.md docs/arch-install.md docs/arch-install.uk.md docs/modules.md`
check: after ./install.sh on the live session:
        1. Super + Space -> Configuration lists a "Monitor layout" row (desktop and laptop); opening it runs the monitor flow in a terminal (rofi alone cannot drive it: the diff/confirm need a TTY)
        2. apply-first: pick a layout, confirm the write — the new layout applies at once and a notification says "Monitor layout applied — the previous layout returns in 15 s unless you keep it"; answering "Keep this layout" within 15 s cancels the restore ("Monitor layout kept"); dismissing/ignoring the ask restores the previous layout after 15 s ("Monitor layout restored") even with the terminal closed
        3. the previous hosts/<host>/monitors.conf.sh, hand-written notes included, lands in the backup (~/.dotfiles-backup/...) before the rewrite, and the flow warns that hand-written notes only survive there
        4. README(.uk) Settings bullet and both arch-install guides' Monitors/Wallpaper steps now name the control center entries
done: User verified live after ./install.sh (2026-12-18): the Monitor layout row opens the flow, apply-first + 15 s watchdog keep/restore works even with the terminal closed, hand-written notes survive in the backup, docs point at the control center.
notes: 2026-12-12 user directive after the 060/112 retro (found while checking
  the README "Settings" bullet against lib/menu.sh: the settings submenu has no
  inbound link, `grep -c menu:settings lib/menu.sh` = 0). Overlaps task 113
  (rofi workspace layout editor, a manual per-monitor picker): at pickup decide
  whether 113's editor page subsumes this entry or they coexist — the user's
  directive here prefers reusing `configure_monitors` over new code. Overwrite
  evidence: lib/monitors.sh `write_repo_monitors` rebuilds the file with printf
  and installs it over the target after a diff + confirm; hosts/desktop/
  monitors.conf.sh carries hand-written lines the generator never emits.
  Confirm evidence: `write_repo_monitors` shows `diff -u` then
  `tui_confirm "Write this monitor layout?" yes`. Docs evidence: README.md:116,
  README.uk.md:120, docs/arch-install.md:102,111, docs/arch-install.uk.md:104,113.
  2026-12-12 user correction to subtask 4: confirm-before-apply is not
  black-screen protection (the user may be blind to a black screen, and a
  rejected prompt still means the session already broke). New mechanism: apply
  first, then ask to keep, auto-restore the saved previous layout after 15
  seconds without an answer. The watchdog must survive the control center and
  the launching terminal dying (setsid / transient systemd user unit) — the
  timer is the guarantee, the ask is best-effort. Subtask 1's rofi
  investigation must also cover how the saved-preset restore path re-renders
  (`render_monitors` / `configure_monitors` internals) detached from a TTY.
  2026-12-12: the input.lua side of the same regenerate-whole-file pattern is task 123 (mouse-tune.sh); align with 123 if building a shared preserve/merge mechanism.
  Optimization task 132 (todo/, runs AFTER 121) removes the unreachable settings submenus from lib/menu.sh (vestigial since 24c4324); it maps the monitors item to your control-center monitor-layout entry — configure_monitors stays either way, and 132's replacement table cites your entry, so 121 landing first is a prerequisite.
  2026-12-16 pickup (autonomous): subtask 1 findings. (a) write_repo_monitors (lib/monitors.sh:98) rebuilds hosts/<host>/monitors.conf.sh whole via printf; both shipped presets carry hand-written comment blocks the generator never emits (desktop: 'No preset' block + app-ws note; laptop: template header + example block + app-ws note) — confirmed lost on rewrite. (b) configure_monitors from rofi does NOT work: tui_confirm returns 1 without a TTY (lib/tui.sh:87), tui_radio_index needs -t 0 for whiptail/dialog and the plain fallback returns 1 without a TTY (gum paths are unguarded but gum needs a TTY for its UI) — so the entry must run in a terminal, the repo's established pattern for interactive tools (Mouse/Tide/Monitors-status use run_terminal). (c) Restore path detached from a TTY: render_monitors never prompts (copy_file is silent); write_repo_monitors WOULD refuse (tui_confirm no-TTY), so the watchdog must install the saved preset directly, then render_monitors + hyprctl reload — exactly what task 113's ws_edit_monitor does after a rofi pick. (d) Overlap with 113: coexist — 113's Workspaces row is a rofi-native per-monitor ws-range picker; 121's entry reuses configure_monitors (full layout: count/order/mode/scale/position + preset/edit options) per the user directive. Decision on subtask 2 (hand-written content): chose the task's third option, 'warn and keep' — the entry backs the preset up via backup_path BEFORE configure_monitors runs (the backup doubles as the watchdog restore source), warns that the generated layout replaces the file and that hand-written notes only survive in the backup, and write_repo_monitors' existing diff+confirm still shows the exact lost lines before writing. Rejected preserve/merge: the shipped hand-written blocks go stale after a real layout is written (desktop's 'No preset' note), marker blocks would need edits to both tracked host presets, and these files are designed to be regenerated (laptop header says so); backup_path keeps them recoverable through the installer's restore flow. Design: new modules/control-center/home/.local/bin/dotfiles-monitor-layout.sh with 'layout' (interactive flow) and 'watchdog <saved> <keep-file> <secs>' modes; control center Configuration row 'Monitor layout' gated on $ROOT only (visible desktop+laptop, no hyprctl requirement), routed via run_terminal --hold; watchdog detached with (setsid ... &) like sound_page, 15s timer, keep answer = touch file, no answer = restore; watchdog cleans its own run dir (helper must not delete keep_file before the watchdog's final check — race). HOST_NAME from detect_host_type (install.sh:160 pattern). Tests: sourceable guard on the helper (CC pattern) + entry-exists/gate/route checks per host type; watchdog restore/keep-cancels run as real script invocations with stubs.
  2026-12-16: implementation landed (helper dotfiles-monitor-layout.sh + Configuration row 'Monitor layout' gated on $ROOT + tests). Mutation checks per tests/AGENTS.md: (1) removed the Configuration row block -> tests/control-center.sh RED (1 fail: 'Monitor layout entry'), restored from copy -> GREEN 93/0; (2) restore_previous install -> true -> RED (2 fails: watchdog restore + layout restore), restored (diff -q clean) -> GREEN 93/0. Note: bash 5.3 rejects an empty if/then/fi block — keep that in mind when mutating blocks in this repo.
  2026-12-16: spec-review follow-ups. (1) Trailing newline: the new helper shipped without one; style.sh only checks tracked files, so it went green untracked and would fail after commit — appended (verify with od). (2) Late keep: if the user answers Keep after the watchdog already restored, the keep branch now checks whether the watchdog's run dir is gone and notifies 'arrived after the auto-restore window' instead of claiming 'kept'; the restore branch needs no check (restore_previous is idempotent). (3) setsid question answered: setsid ships with util-linux, which is in Arch's base group (pacman -Si base lists util-linux; pacman -Qo /usr/bin/setsid on the dev host) — guaranteed on any Arch install, so the no-setsid notify is a non-Arch safety valve, not a broken guarantee. (4) First run with no preset (spec-silent question): write_repo_monitors skips diff+confirm when the target does not exist (lib/monitors.sh:143), so the first layout applies unconfirmed — that is the apply-first design (the timer is the guarantee, not a prior confirm); a watchdog timeout with no saved preset removes the new preset and render_monitors falls back to detection (restore_previous's else branch), i.e. 'previous' = no preset = auto. Intended.
  2026-12-16: make check after review fixes: lint ok, test ok (full suite green; tests/control-center.sh 94/94 incl. the new late-keep test), doctor ok; audit FAILED pre-existing and unrelated — 'Monitor portability' flags docs/agents/tool-docs/hyprland.md (git-ignored tool-doc), same failure as task 113's make check; covered by todo/155, whose notes now cite this run. Task 121's diff adds no monitor names outside the check's exclusions (grep of the diff). Code review: Standards axis found no documented-standard breaches; fixed the header comment (the helper itself runs the watchdog detached, not the control center), reworded the digest-branch comment (a rejected write confirm exits earlier), deduplicated the watchdog's triple rm -rf. Spec axis: trailing newline appended to the new helper (style.sh only checks tracked files, so it would fail post-commit); late-keep now checks the watchdog's run dir and reports the closed window instead of claiming 'kept', with a test + mutation check (red 93/1 -> green 94/94, restore diff-verified); setsid guaranteed on Arch (util-linux in base); first-run-no-preset unconfirmed apply confirmed as intended apply-first design.
