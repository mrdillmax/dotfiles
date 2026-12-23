# Code comments: scripts, lib, tests

Second slice of the docs and comments rewrite. Audit and rewrite code
comments in `scripts/`, shared libs and `tests/`.

- [x] Audit comments in `scripts/`, shared libs and `tests/`: add missing
      agent-useful ones (non-obvious context, gotchas, reasons), keep or
      rewrite developer comments, delete obvious, inflated or stale ones
- [x] No beginner explanations in code — only concise gotchas and
      developer comments (beginner text belongs to README and docs/, task
      059)
- [x] make lint + ./tests/run.sh; code-review; commit; move to unverified

Notes: part of the old docs task (split 2026-12-07); the code-comment audit
       is split into two tasks: this one (scripts/lib/tests) and 061
       (modules/ + final style pass). AGENTS.md files are excluded. Depends
       on 059 (user-facing docs) so the two audiences stay separate.

---
date: 2026-12-12
commit: `950eb4c`
files: `install.sh lib/dns.sh lib/modules.sh lib/services.sh lib/system.sh scripts/install-spicetify.sh system/cpupower/cpupower system/makepkg/makepkg.conf.preset system/pacman/pacman.conf.preset system/ram-cache/99-ram-cache.conf system/services/services.conf tests/control-center-rofi.sh tests/fish-autologin.sh tests/greeter.sh tests/modules-select.sh tests/optional-modules.sh`
check: Comment-only change, nothing to see live: skim git show 950eb4c (rewritten headers in system/cpupower, system/ram-cache, pacman/makepkg presets, services.conf and the install.sh/lib/system.sh safety-model lines) and confirm ./install.sh --dry-run still behaves as before.
done: Verified live by the user (2026-12-12): comment-only change; install.sh --dry-run unaffected.
notes: 2026-12-10 (user): extend the audit to the file headers under system/ — AI-style openings like 'Installed only with: sudo ./install.sh --system' (system/cpupower/cpupower, system/ram-cache/99-ram-cache.conf) and '# Documentation-only preset. install.sh merges ...' (system/pacman/pacman.conf.preset, system/makepkg/makepkg.conf.preset). Rewrite concisely, human-to-human, via technical-documentation + stop-slop (same rules as task 059).
  2026-12-12 (agent): plan — (1) audit comments in scripts/, lib/, tests/ + headers under system/ (per user note); rewrite per technical-documentation + stop-slop; (2) fix the two stale headers handed over by 059: lib/system.sh:2-3 and install.sh:9 contradict actual behavior; (3) add final newlines to tests/control-center-rofi.sh and tests/fish-autologin.sh (pre-existing style.sh failures noted by 059); (4) make lint + ./tests/run.sh; code-review; commit; unverified.
  2026-12-12 (agent): audit findings — edit list: (1) install.sh:9 safety-model line false (system stage DOES enable/restart services, daemon-reload, grub-mkconfig + mkinitcpio -P after confirmed boot files) + :28 'no longer exposes' historical phrasing; (2) lib/system.sh:2-3 same false claim; (3) lib/dns.sh:2 header cites dead --system flag; (4) lib/services.sh:16 cites dead --all; (5) lib/modules.sh:9 + tests/optional-modules.sh:3 cite task 105 (git-ignored, pending) — drop pointers, keep facts; (6) scripts/install-spicetify.sh:129-130 duplicated comment lines; (7) system headers per user note: cpupower, ram-cache, pacman/makepkg presets (presets are NEVER read by code — merge is built by awk in lib/system.sh; @NPROC@ is illustrative only); (8) system/services/services.conf:2 'never started' false — enable_system_services runs systemctl enable --now; (9) tests/greeter.sh:71-72 historical parenthetical about 054; tests/modules-select.sh:2 'no longer' phrasing; (10) final newlines: tests/control-center-rofi.sh, tests/fish-autologin.sh (059 handoff). Out of scope, recorded elsewhere: dead-flag hint STRINGS (lib/system.sh:158,191 --iface/--autologin-user; lib/uninstall.sh:17,123,159,167; lib/services.sh:49; others already in task 112) — extend 112 notes; install.sh:29-44 DO_SYSTEM/FORCE/WALLPAPER_ARG/IFACE_ARG/AUTOLOGIN_USER_ARG/CURSOR_*_ARG never set outside defaults/tests — dead-state finding for task 118. tests/style.sh requires em-dash title in system/{grub,mkinitcpio,unbound,pihole/dotfiles-dnsmasq,zram} headers — do not touch those.
  2026-12-12 (agent): DONE. Audit found most existing comments already agent-useful; fixed 16 files: 2 stale safety-model headers (059 handoff), 4 AI-style system/ headers (user note), 2 stale 'never started'/false claims, 3 dead-flag comment references (--system/--all/--modules), 2 task-number pointers (105), 1 historical parenthetical (054), 1 duplicated comment, 1 'no longer' phrasing pair, 1 intent comment added (pacman_proposal), 2 final newlines (style.sh now fully green: 735 passed, 0 failed; baseline had 2 failures). Code-review both axes pre-commit: Standards caught a false claim in my own install.sh rewrite (user services are enabled via finish_install/enable_services outside the system stage) — fixed to two true bullets; Spec found one stale --modules section comment in tests/modules-select.sh — fixed. Out of scope, handed off: dead-flag hint strings + test output strings -> 112 notes (incl. lib/system.sh:158,191, lib/uninstall.sh, tests strings); DO_SYSTEM/FORCE never set in production so /etc restore/uninstall branches are unreachable -> 058 notes. NOTE: task 112 was accidentally moved to blocked/ mid-session and moved back to todo/; its meta block now exists (legal for todo/).
