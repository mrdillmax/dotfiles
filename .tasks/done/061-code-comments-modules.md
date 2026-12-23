# Code comments: modules and final style pass

Third slice of the docs and comments rewrite. Audit comments under
`modules/`, then unify the whole rewritten set.

- [ ] Audit comments under `modules/`: same rules as 060 — agent-useful
      gotchas, developer comments, delete obvious/inflated/stale ones; no
      beginner explanations in code
- [ ] Final pass: unify the style across everything rewritten in 059-061
      (docs and comments), one consistent voice
- [ ] make lint + ./tests/run.sh; code-review; commit; move to unverified

Notes: part of the old docs task (split 2026-12-07); the code-comment audit
       is split into two tasks: 060 (scripts/lib/tests) and this one.
       AGENTS.md files are excluded. Depends on 059-060; runs last in the
       whole sequence (049-061).
       2026-12-12 (agent): baseline green — make lint ok, ./tests/run.sh
       735 passed / 0 failed (matches the 060 handoff).
       2026-12-12 (agent): audit findings — modules/ comments are mostly
       agent-useful already (049-058 audited them); edit list:
       (1) waybar-network.sh — old verbose style: 7-line essay header,
       '# ----' banner blocks, 'We detect/We use', double spaces after
       periods; rewrite to the 060 concise style;
       (2) waybar/style.css header — broken: 'this file only maps those
       colours to' is truncated mid-sentence and 'colours.css' vs
       'colors.css' inconsistent (generated file is colors.css, per
       matugen config.toml.in output_path + the @import below);
       (3) idle/hypridle.conf.in:16 — 'The first stage brightens the panel
       down' is the wrong verb; the dim stage dims (idle-dim.sh: 'Never
       brighten the panel to reach the dim level');
       (4) dotfiles-control-center:591,594 — two comments without terminal
       punctuation and an awkward 'which checks have nightlight.sh';
       unify with the rest of the file (722 was overcounted in the first
       audit pass — it already had punctuation);
       (5) binds-cheatsheet.sh:75-76 — tautological 'Normalize a "MOD +
       KEY" combo to the "MOD + KEY" form'; the code only normalizes
       spacing around '+' and runs of spaces; rephrase accurately.
       Kept unchanged (verified, not slop): kitty.conf (2507 lines, 1729
       upstream '#'': documentation of its own options), btop.conf.in
       (btop default-config docs), split-monitor-workspaces/plugin/
       (vendored, own LICENSE), matugen btop.theme + midnight/system24
       + spicetify Sleek/user.css (vendored per THIRD_PARTY.md),
       firefox youtube/github/bitwarden user CSS (region-label comments,
       casual human notes), all other modules/ shell scripts (comments
       verified useful: version gotchas, state-file contracts, upstream
       issue refs). Fact-checks passed: control-center header 'eight
       top-level pages' matches control_center_pages(); record.sh enum
       (region/monitor/window) shared with record_page + tests/record.sh;
       autostart.sh 'old hyprland.lua start block' is a real history
       (70702d7 removed it).
       2026-12-12 (agent): final style pass over 059-060 output —
       grep for slop markers (simply/just/please/note that/we+verb,
       double spaces after periods) over README*, docs/arch-install*,
       docs/system.md, install.sh, lib/{dns,modules,services,system}.sh,
       scripts/install-spicetify.sh, system/ headers: clean (two legit
       hits only). No cross-file voice inconsistencies found; 059-061
       already share one voice.
       2026-12-12 (agent): edits done (5 files, comment-only):
       waybar-network.sh rewritten to 060 style (header, banners removed,
       "We" removed, 5 obvious inline comments dropped, FIFO rationale
       kept); style.css header repaired (truncated sentence + colours.css
       -> colors.css); hypridle.conf.in "brightens" -> "dims" (matches
       idle-dim.sh); control-center:591,594 reworded (reachability now
       names the menu-entry ensure_config_dep path, verified: menu:1955
       -> nightlight_page -> nightlight_temp_page:675, no other callers);
       binds-cheatsheet normalize_combo comment de-tautologized (matches
       the sed: spacing around "+" + space runs only). Post-edit:
       make lint ok, ./tests/run.sh 735/0 (same as baseline). Residual
       double-space hits are upstream kitty.conf docs (kept). code-review
       launches on both axes.
       2026-12-12 (agent): code-review Standards axis: no hard violations;
       all factual claims verified (hypridle "dims", control-center
       reachability path, binds-cheatsheet sed, style.css colors.css).
       One fix applied: waybar-network.sh header said link state comes from
       `nmcli monitor`; print_status actually reads `nmcli device status`
       (monitor output is discarded, only wakes the loop) — reworded.
       Pre-existing, out of scope, handed off: waybar-network.sh:57 emits
       a literal "\\uf071" (double backslash) while the other icon branches
       pass real chars via %s — both render in waybar, but inconsistent;
       candidate for a behaviour task (tests/waybar-*.sh touch this file).
       2026-12-12 (agent): code-review Spec axis: no missing work, no
       scope creep; independent tree scan clean (no unpunctuated one-liners,
       no we+verb, no double spaces, no truncated sentences, no essay
       banners); same waybar-network.sh header finding as Standards —
       already fixed before this report landed. Post-review re-run after
       the header fix: make lint ok, ./tests/run.sh 735/0. Committing.

---
date: 2026-12-12
commit: `c97cdd4`
files: `modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh modules/control-center/home/.local/bin/dotfiles-control-center modules/idle/home/.config/hypr/hypridle.conf.in modules/waybar/home/.config/waybar/style.css modules/waybar/home/.local/bin/waybar-network.sh`
check: Comment-only change, nothing to see live: skim git show c97cdd4 and confirm the Waybar network module and the Control Center night light page still behave as before (no code changed).
done: User verified live (2026-12-12): comment-only diff, no behavior change.
