# Waybar unified update indicator

One waybar module that shows every pending update in one place: pacman
repos + AUR (via yay) plus dotfiles-repo commits behind GitHub. It
replaces the current dotfiles-only `custom/update` module behavior;
clicking it opens one terminal that updates BOTH the dotfiles repo
(git pull) and the system (yay -Syu) interactively.

Repo state checked 2026-12-19:

- `custom/update` (config.jsonc lines 39, 166-173) runs
  modules/waybar/.local/bin/waybar-update.sh, which reads a cached
  GitHub check via `dotfiles-update-check.sh --json` and shows the
  behind-count only; style: style.css `#custom-update` blocks.
- `dotfiles-update-check.sh` lives in the control-center module
  (modules/control-center/.local/bin/) and is shared: control-center's
  update page (dotfiles-control-center update_page, ~line 2905) and
  tests/control-center.sh, tests/control-center-rofi.sh,
  tests/update-check.sh all use it. It must stay; the waybar module
  only consumes its output.
- update_page already has the pieces the click needs, as separate menu
  items: "Update repo + AUR" -> `run_terminal --hold "yay -Syu"` (with
  AUR_GPG_FLAGS; `sudo pacman -Syu` fallback when no AUR helper) and
  "Pull repo" -> `run_terminal --hold "git -C $ROOT pull --ff-only"`;
  "Installer" (`./install.sh`) stays separate. The waybar click becomes
  a shortcut combining the first two.
- scripts/doctor.sh:583 lists `custom/update` among expected waybar
  modules; style.css and config.jsonc reference the id.
- yay is the repo's AUR helper with a manual fallback (lib/packages.sh
  `command -v yay`); yay is installed on the host but absent from
  packages/catalog.tsv.

Target behavior (confirmed with the user 2026-12-19):

- Sources: pacman official repos (`pacman -Qu` against refreshed sync
  DBs) + AUR upgrades via yay + dotfiles commits behind.
- One icon with the total pending count; module empty/hidden when
  nothing is pending; tooltip breaks the count down by source.
- Click: one terminal (kitty, --hold pattern) updating BOTH, in order:
  `git -C <repo> pull --ff-only` (dotfiles repo), then `yay -Syu`
  (system + AUR; `sudo pacman -Syu` fallback without an AUR helper,
  mirroring update_page). Interactive, no silent sudo; --hold keeps
  output readable. Re-running install.sh after the pull stays a
  separate control-center action, not part of the click.
- Refresh: a systemd user timer once a day refreshes pacman sync DBs,
  recounts all sources, writes the cache, and pings waybar; the module
  reads the cache so waybar startup stays instant.

- [ ] Unified script (extend or replace
      modules/waybar/.local/bin/waybar-update.sh): sum pacman + AUR +
      dotfiles-behind counts from cached sources, emit waybar JSON
      (icon, total, class, per-source tooltip), empty text when zero;
      keep consuming dotfiles-update-check.sh, do not modify it.
- [ ] Daily refresh: systemd user service + timer (register via
      modules/waybar/module.conf SERVICES=()) that refreshes pacman
      sync DBs, recounts `pacman -Qu` + AUR + dotfiles behind, writes
      the cache, pings waybar (pkill -RTMIN+ pattern per existing
      usage).
- [ ] On-click: one command updating repo then system
      (`git -C <repo> pull --ff-only`; then yay/pacman -Syu), opened in
      kitty --hold; resolve the repo root from the stowed symlink chain
      (modules/AGENTS.md layout-bound paths) with a graceful fallback
      when not found; mirror update_page's AUR_GPG_FLAGS and helper
      fallback; verify kitty/yay flags against installed versions per
      docs/agents/tool-docs before writing.
- [ ] Wiring: keep or rename the `custom/update` id — if renamed, grep
      the old name so no reference survives (config.jsonc, style.css,
      scripts/doctor.sh:583); style following the existing
      `#custom-update` pattern (matugen colors).
- [ ] yay availability: decide whether to add yay to
      packages/catalog.tsv (no entry today though lib/ shells out to
      it) or keep the manual-install fallback; follow
      packages/AGENTS.md column order.
- [ ] Tests per tests/AGENTS.md with stubbed pacman/yay/dotfiles-check
      on PATH (patterns: tests/update-check.sh, tests/control-center.sh
      stubs); existing control-center/update-check tests must stay
      green; run make lint and the matching ./tests/run.sh pattern.

---
date: 2026-12-19
commit: `54f3569`
files: `modules/waybar/.local/bin/waybar-update.sh modules/waybar/module.conf modules/waybar/.config/waybar/style.css modules/waybar/.config/systemd/user/waybar-update-refresh.service modules/waybar/.config/systemd/user/waybar-update-refresh.timer tests/waybar-update.sh tests/waybar-monitor.sh`
check: 1. Run ./install.sh (waybar module), then: systemctl --user is-enabled waybar-update-refresh.timer prints enabled and systemctl --user list-timers shows its next run. 2. The waybar badge shows the total pending count (host currently has ~70 repo updates pending) with a per-source tooltip (repos/AUR/dotfiles); clicking it opens ONE kitty window that first runs git pull --ff-only on the dotfiles repo, then the interactive system update (yay -Syu with GPG keyserver flags; sudo pacman -Syu without an AUR helper), ending with a 'pending updates: ...' line; the window stays open (--hold). 3. Optional: run 'sudo -n true' — if it fails (no NOPASSWD sudoers), the daily timer silently skips the pacman DB sync and repo counts may be stale until a manual sudo pacman -Sy; decide whether to add a NOPASSWD entry or accept that.
notes: Findings 2026-12-19: yay v13.1.0 installed; 'yay -Qua' lists AUR-only upgrades (verified live: 3 lines, all pacman -Qm foreign; 'pacman -Qu' = 70 repo, 'yay -Qu' = 73 = repo+AUR). Refresh design: 'sudo -n pacman -Sy' best-effort (sandbox sudo fails no_new_privs; live sudoers unverified) - without it pacman -Qu uses the last synced DBs, still useful. tests/waybar-monitor.sh asserts the OLD waybar-update.sh behaviour (alt/class 'behind', click-notify) - must be updated with the rewrite. docs/modules.md is generated (scripts/modules-doc.sh) and tests/optional-modules.sh checks it is current - regenerate after the module.conf SERVICES change. catalog decision: keep yay out of packages/catalog.tsv (catalog drives pacman installs; paru is absent too; lib/packages.sh already has the manual fallback). kitty native --hold verified in docs/agents/tool-docs/kitty.md; repo caller form: kitty --class dotfiles-control-center -e bash -lc.
  Implemented 2026-12-19: waybar-update.sh rewritten (read=cache JSON, --refresh=recount+cache+ping, --click=one kitty --hold terminal: git pull --ff-only then paru/yay(gpgflags)/sudo pacman -Syu + trailing --refresh); new units waybar-update-refresh.{service,timer} (OnCalendar=daily, Persistent=true) registered in module.conf SERVICES; style.css class behind->updates; config.jsonc untouched (id custom/update kept, signal 9 kept); yay stays out of catalog.tsv (decision above). Read mode self-heals: cache missing or older than 26h (UPDATE_CACHE_MAX_AGE) fires a background --refresh so a missing timer still updates the badge. Test baseline green before changes: update-check 16, waybar-monitor 19, control-center 156. After: waybar 38 (waybar-update.sh new 19 checks; waybar-monitor trimmed of the old update section), update-check 16, control-center 156, style 136, optional-modules 34, make lint ok. docs/agents waybar.md + rolling-updates.md updated (git-ignored). Remaining: mutation checks (Check subagent), code-review, commit, move to unverified.
  Mutation checks (Check subagent, tests/waybar-update.sh): mutation 1 total=$((repo + aur + dotfiles)) -> $((repo + dotfiles)) went RED (badge 5 instead of 6, FAIL read output line); mutation 2 AUR_GPG_FLAGS=() went RED (yay '' -Syu, no keyserver, FAIL click command line). Each mutation failed exactly its one target check; restores byte-identical, trailing newline intact, test green 19/0 after both. (Brief quoted PASS-branch names; the test prints the failing reason instead - same behavior.)
  Review aggregation 2026-12-19. Standards (5 judgement, 0 hard): FIXED - renamed local n->behind in do_refresh; added waybar-update.sh to the layout-bound inventory in modules/AGENTS.md (git-ignored, never staged). KEPT with reasons - AUR_GPG_FLAGS/helper cascade duplicated from control-center update_page (task says 'mirror'; keep-copies pattern, mutation 2 covers this copy); kitty-only click without x-terminal-emulator fallback (task says kitty; custom/units precedent in the same config.jsonc); jq unguarded in the new test (jq is catalog default=yes; tests/waybar-monitor.sh precedent). Spec (1 partial, 2 creep, 0 wrong): sudo -n pacman -Sy is the only silent option inside a user service - live sudoers unverified, user check 3 covers the NOPASSWD decision; background self-heal on missing/26h-old cache and the trailing --refresh in the click command are deliberate additions beyond the spec (badge drops after a click update), recorded here. Final state: commit 54f3569, tests green (waybar-update 19, waybar 38 total, update-check 16, control-center 156, style 136, optional-modules 34), make lint ok, mutation checks red/green recorded above.
