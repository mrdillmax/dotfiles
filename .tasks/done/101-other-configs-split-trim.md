# Split and trim other oversized configs (kitty first)

Inventory the remaining oversized configs and split or trim the ones that
are genuinely unwieldy, starting with kitty.conf (~2500 lines, though most
of it is upstream default documentation; the live part is a small set of
options plus `include themes/Matugen.conf`). waybar is already split
(config.jsonc + style.css) — check it only for consistency. Goal: every
config file short enough to navigate, without changing rendered output.

- [x] Inventory configs over ~300 lines (kitty.conf, control-center script,
      binds-cheatsheet.sh, spicetify user.css, vesktop settings.json,
      waybar) and mark: splittable, trimmable, or leave as-is with a reason
- [x] Confirm the keep/trim/split list with the user
- [x] Trim/split the approved kitty.conf: keep the matugen include and all
      active options byte-identical in effect; record what was removed
- [x] `make lint` and `./tests/run.sh` green
- [ ] Live check: kitty renders identically after `./install.sh`

Notes: depends on 100 (hyprland split) finishing first — same touch area
       (modules/, tests/), and the user named Hyprland as the priority.
       kitty.conf comes from upstream defaults with fold markers; trimming
       docs is safe only if no test or script greps the removed text —
       grep first. vesktop settings.json and spicetify CSS are app-managed
       or upstream files: prefer leave-as-is unless the user objects.
       Motivation (user, 2026-12-09): configs are one crowded blob,
       inconvenient to navigate.

---
date: 2026-12-13
commit: `dfeb2dd`
files: `THIRD_PARTY.md modules/kitty/home/.config/kitty/kitty.conf`
check: After ./install.sh, open kitty: colours, font, padding, opacity and blur match the previous look, and ~/.config/kitty/kitty.conf is the short version.
done: kitty.conf trimmed from 2507 to 25 lines with identical rendering; other oversized files left as-is with reasons recorded.
notes: kitty.conf active lines: font_family, font_size, cursor, cursor_trail, url_color, initial_window_width/height, window_padding_width, tab colors, background/foreground, background_opacity 0.9, background_blur 1, selection colors, color0-17, include themes/Matugen.conf (last). Hardcoded Kanagawa palette is overridden by the matugen include except color16/17 (not in modules/matugen/home/.config/matugen/templates/kitty.conf) — those two must stay to keep output identical. Verified with kitty 0.51.1 config parser (PYTHONPATH=/usr/lib/kitty): a missing include is ignored with a warning, so dropping the static palette changes output only when themes/Matugen.conf was never generated (installer runs matugen, lib/theme.sh). No test or script parses kitty.conf contents; control-center only opens it for editing (line 1815). THIRD_PARTY.md line 59 attributes the file to kitty's example config.
  User decisions (2026-12-13): kitty.conf -> minimal form (~45 lines, static palette dropped, color16/17 and the include kept); control-center script -> leave as-is, reason recorded here (it is bash code, not a config; splitting into sourced files is a separate refactor). Only kitty.conf is trimmed; every other oversized file is vendored upstream, app-managed, already split, or code.
  Verification: parsed old (HEAD) and new configs with kitty 0.51.1 (PYTHONPATH=/usr/lib/kitty, same sample themes/Matugen.conf for both) — every effective option identical, only config path fields differ. make lint ok; ./tests/run.sh 63 files, 947 passed, 0 failed. Code-review finding fixed: the palette-range comment now says 0-15, 232-240, 243-245, 248-255. Unrelated pre-existing working-tree change modules/apps/home/.config/dolphinrc ([Search] What=FileContents) is not this task's work — leave it untouched, do not commit it here.
  moved to unverified 2026-12-13; dolphinrc left uncommitted as pre-existing user work.
