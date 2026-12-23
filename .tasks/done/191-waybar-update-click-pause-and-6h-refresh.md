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
commit: `ea9d47b`
files: `modules/waybar/.local/bin/waybar-update.sh tests/waybar-update.sh docs/agents/tool-docs/waybar.md`
check: 1. After ./install.sh (waybar module), click the update badge: ONE terminal runs git pull then yay -Syu and ends with '[exit N] Press any key to close.'; the window stays until a key is pressed and never shows fastfetch. 2. Without any manual action, stat ~/.cache/dotfiles/update-summary shows fetched refreshed within ~6h, and after a manual system update the badge count drops.
done: User verified live 2026-12-23: the click terminal ends with '[exit N] Press any key to close.' and waits for a key without fastfetch; the badge cache refreshed inside the 6h window and counts drop after a manual update.
notes: 2026-12-23: mutation checks (Check subagent) red/green: re-adding --hold -> FAIL 'the click opens one terminal ... waits for a key'; 21600->93600 -> FAIL 'a 25h-old cache triggers a background recount'; restores byte-identical, 21/0 green after both. make lint ok; tests/waybar-update.sh 21 passed 0 failed (19/0 before). modules/apps/.config/micro/settings.json left unstaged (pre-existing user change). Live $HOME unreadable from the sandbox; diagnosis came from journalctl + the user's pasted live output.
