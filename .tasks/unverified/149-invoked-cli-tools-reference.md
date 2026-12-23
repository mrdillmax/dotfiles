# Tool docs: invoked CLI tools reference

Create reference files per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add INDEX.md rows.

Bar: maximal verified info — man, `--help`, upstream docs, installed
version. Installed version wins on disagreement; note it. Group by
function; one file per cluster is fine.

- [x] Verify versions (`pacman -Q grim slurp grimblast-git swappy
      wl-clipboard cliphist wl-clip-persist-git udiskie udisks2
      ddcutil rofimoji hyprpicker wtype nwg-look awww hyprpolkitagent
      hyprland-per-window-layout kopia-bin kconfig hyprshutdown
      hyprsysteminfo gum fzf jq syncthing vmtouch stow`; brightnessctl
      and powerprofilesctl were not installed on 2026-12-13).
- [x] Clusters: screenshots (`grim.md`: grim, slurp, grimblast,
      swappy), clipboard (`clipboard.md`: wl-copy/wl-paste, cliphist,
      wl-clip-persist), storage (`storage.md`: udiskie, udisksctl,
      ddcutil, brightnessctl), input/pickers (`input-tools.md`:
      wtype, hyprpicker, rofimoji, nwg-look, gum, fzf), Hyprland
      helpers (`hypr-helpers.md`: awww, hyprpolkitagent,
      hyprland-per-window-layout, hyprshutdown, hyprsysteminfo,
      kbuildsycoca6, kopia-ui), titlebar stack (`python-gobject`,
      gtk3, gtk-layer-shell as used by hypr-float-titlebar.py),
      misc (`misc-tools.md`: jq, syncthing, vmtouch, stow, pacman
      helpers yay/paru).
- [x] Cover repo callers for each cluster (grep `modules/`, `lib/`).
- [x] Update INDEX.md.

---
date: 2026-12-18
commit: `none`
files: `docs/agents/tool-docs/INDEX.md docs/agents/tool-docs/INVENTORY.md docs/agents/tool-docs/screenshots.md docs/agents/tool-docs/clipboard.md docs/agents/tool-docs/storage.md docs/agents/tool-docs/input-tools.md docs/agents/tool-docs/hypr-helpers.md docs/agents/tool-docs/titlebar-stack.md docs/agents/tool-docs/misc-tools.md`
check: On disk (docs/agents/ is git-ignored, nothing to commit): ls docs/agents/tool-docs/ shows the five new cluster files (storage.md, input-tools.md, hypr-helpers.md, titlebar-stack.md, misc-tools.md) next to screenshots.md/clipboard.md; grep INDEX.md for each file name finds its rows; INVENTORY.md shows udisks2 2.12.1-1 and kconfig 6.33.0-1 (drift fixed) and 'see storage.md'-style pointers on the tier-2 rows.
notes: Depends on: 085 (layout + stamp format). Created 2026-12-13 from 085 split.
  Versions verified 2026-12-17 (pacman -Q): grim/slurp 1.5.0-2, grimblast-git r168.57baf31-1, swappy 1.8.0-1, wl-clipboard 1:2.3.0-1, cliphist 1:0.7.0-2, wl-clip-persist-git 0.5.0.r0.ge26fde0-1, udiskie 2.8.2-1, udisks2 2.12.1-1 (INVENTORY drift: says 2.12.0-1), ddcutil 3.0.2-1, rofimoji 6.8.0-1, hyprpicker 0.4.8-1, wtype 0.4-2, nwg-look 1.2.1-1, awww 0.12.1-1, hyprpolkitagent 0.2.0-5, hyprland-per-window-layout 2.17-1, kopia-bin+kopia-ui-bin 0.23.1-1, kconfig 6.33.0-1 (INVENTORY drift: 6.32.0-1), hyprshutdown 0.1.2-5, hyprsysteminfo 0.2.0-1, gum 2.0.2-1, fzf 0.75.0-1, jq 1.8.2-1, syncthing 2.2.0-1, vmtouch 1.3.1-1, stow 2.4.1-1; brightnessctl+powerprofilesctl not installed (as task said).
  Sandbox findings: grimblast needs HYPRLAND_INSTANCE_SIGNATURE (got 'grimblast usage' via stubbed hyprctl); hyprsysteminfo binary BROKEN on host — ldd: libhyprtoolkit.so.7 not found, host has hyprtoolkit 0.8.0-1 providing .so.8 (soname bump vs package build); hyprpolkitagent binary lives at /usr/lib/hyprpolkitagent/hyprpolkitagent; kopia-ui is an Electron app at /opt/KopiaUI/kopia-ui (kopia-ui-bin package); hyprland-per-window-layout is a daemon (no --help, 'Another instance is running.'); wtype --help wants an argument; man dumps in personal/scratch-149/ (git-ignored).
  storage.md written 2026-12-18 (udiskie/udisksctl/ddcutil man+help from scratch-149; brightnessctl upstream man fetched from Hummer12007/brightnessctl master brightnessctl.1, not installed). Disagreement found: ddcutil man says --noverify default, installed 3.0.2-1 --help says --verify default (help wins). udisksctl has zero repo callers (INVENTORY 'disk scripts' label wrong — fix pending). waybar has a tray module (config.jsonc:40,321) so udiskie --tray has an SNI host.
  2026-12-18: all five remaining cluster files written — storage.md, input-tools.md, hypr-helpers.md, titlebar-stack.md, misc-tools.md; INDEX.md rows added for all 7 files (screenshots.md/clipboard.md rows were missing too); INVENTORY.md drift fixed (udisks2 2.12.1-1, kconfig 6.33.0-1), udisksctl 'disk scripts' label corrected (zero callers), wtype/nwg-look/syncthing rows corrected, see-X.md pointers added to tier-2 rows. Naming: task text said grim.md but prior session used screenshots.md (kept); titlebar cluster file named titlebar-stack.md. New disagreements noted in files: ddcutil --verify default (installed help beats 2024 man), hyprpicker man stale vs 0.4.8 help (-b no-fancy, -n notify, -rz freeze flags), awww man lacks toggle/pause/unpause, vmtouch has no help flag (-h = hardlink count), nwg-look -n flag README-only (unverified), kbuildsycoca6 --global man-only. brightnessctl facts from upstream man (Hummer12007 master brightnessctl.1, 2024-11-18; package not installed). Diff is git-ignored only (docs/agents/), so code-review agents skipped per AGENTS.md; every fact verified against scratch-149 man/help dumps, upstream READMEs fetched 2026-12-18, installed gtk-layer-shell header, or repo greps.
  Retro fix 2026-12-18: 32 tool-docs files (27 pre-existing + 5 new) lacked a final newline — the write tool drops it and make lint/style.sh explicitly exclude git-ignored files, so nothing caught it. All docs/agents/tool-docs/*.md now end with \n (verified tail -c1). Candidate finding raised in retro: a tests/tool-docs.sh consistency check (INDEX rows <-> files) + newline pass would close this gap.
