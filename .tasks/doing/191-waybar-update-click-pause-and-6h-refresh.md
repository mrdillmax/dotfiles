# Waybar update click pause and six-hour refresh

Clicking the update badge opens a terminal where the update runs, then
kitty's `--hold` drops back to the user shell: an interactive fish starts and
covers the update output with fastfetch instead of a hold prompt. The badge
counts also go stale: the cache self-heals only after 26h while Waybar re-reads
every 6h, and the refresh burns a call on `sudo -n pacman -Sy`, which never
works without a password (journal 2026-12-21..23: "a password is required"
every night).

Decisions (user interview 2026-12-23):

- The click terminal keeps the update output until a key closes it, mirroring
  dotfiles-control-center's run_terminal tail (`rc` / `printf` / `read -rsn1`);
  no `--hold`.
- Badge counts recount once every 6h: the cache self-heal threshold drops
  93600 -> 21600, matching the Waybar custom/update interval.
- The refresh drops the silent sudo DB sync: counting repos and AUR needs no
  sudo (`pacman -Qu` / `yay -Qua` read what is already on disk).

- [x] do_click: drop --hold, append the run_terminal pause tail
- [x] do_refresh: drop sudo -n pacman -Sy and fix the comments
- [x] CACHE_MAX_AGE default 93600 -> 21600 with a matching comment
- [x] tests/waybar-update.sh: click asserts the pause tail and no --hold;
      recount asserts no sudo; pin the 6h self-heal with a 25h-old cache
- [x] docs/agents/tool-docs/waybar.md refresh wording
- [ ] mutation checks, make lint, tests, commit, unverified

---
date: 2026-12-23
