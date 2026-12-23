# Tool docs: matugen reference

Create `docs/agents/tool-docs/matugen.md` per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add the INDEX.md row.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version. Installed version wins on disagreement; note it.

- [x] Verify version (`pacman -Q matugen-bin`, was 4.2.0-1 on
      2026-12-13); collect sources: `matugen --help`, matugen's
      upstream repo/docs.
- [x] Write matugen.md: config.toml format (schemes, templates with
      output paths), template syntax ({{ colors... }} placeholders),
      CLI (image/wallpaper source modes, --rw/-r reload watch),
      color scheme names.
- [x] Cover repo usage: `modules/matugen/` (config.toml.in, 20
      templates), how rendered configs land in $HOME.
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/matugen.md docs/agents/tool-docs/INDEX.md`
check: 1. docs/agents/tool-docs/matugen.md exists with sections: CLI subcommands/options, config.toml ([config], [config.wallpaper], [templates.*]), template syntax, repo usage, disagreements. 2. grep -c 'matugen.md' docs/agents/tool-docs/INDEX.md shows 4 new rows. 3. Spot-check stamps: matugen --version prints 4.2.0; matugen --help has no watch flag (grep -ci watch = 0); grep -c '^\[templates\.' modules/matugen/.config/matugen/config.toml.in = 23.
notes: Depends on: 085 (layout + stamp format); several tool docs reference matugen templates. Created 2026-12-13 from 085 split.
  2026-12-17: matugen.md + INDEX.md (4 rows) written. Version confirmed 4.2.0-1 (matugen --version: 4.2.0). Sources: matugen --help (no man page); upstream tag v4.2.0 files src/util/{arguments,config}.rs, src/{template,main,scheme,helpers,cache}.rs, src/wallpaper/{mod,unix}.rs, example/config.toml, CHANGELOG.md; docs site iniox.github.io/docs/matugen/ (old GitHub wiki moved there, banner: no longer updated); repo files. Key findings: (1) NO watch/reload flag exists in any version (task premise '--rw/-r reload watch' wrong; -r is --resize-filter; CHANGELOG 0.1.0..4.2.0 has none) — reloads are post_hook/repo scripts; (2) {{mode}} is lowercase dark/light/smart (docs site says Dark/Light — stale, fixed 3.1.0 #201; repo gtk post_hook adw-gtk3-{{mode}} depends on lowercase); (3) no 'scheme' template variable in 4.2.0 context despite docs site; (4) [config.custom_keywords] gone (old wiki only); (5) scheme type casing: CLI kebab-case vs config PascalCase; (6) cache file naming in 4.2.0 includes scheme type/contrast/lightness (example/config.toml comment stale); (7) v4 features: output_path array, enabled=false, per-template type/mode/index, smart mode needs image source; (8) repo registry = 23 [templates.*] entries over 21 template files (gtk.css→gtk3+gtk4, qt_palette.conf→qt5ct+qt6ct) — task/INVENTORY.md:40 say '20 targets', stale, noted in matugen.md gotchas, left untouched; (9) generate_theme (lib/theme.sh) has zero callers (blocked task 132 grep-verified); hyprland.lua loads colors.lua via pcall(require,'colors'). make lint ok.
  Done 2026-12-17. docs/agents/ is git-ignored (.gitignore:56) -> empty diff: code-review agents skipped per AGENTS step 6; facts verified against sources while writing — every repo claim checked in the cited repo file, every upstream claim checked in v4.2.0-tag source (arguments/config/template/main/scheme/helpers/wallpaper/cache.rs + example/config.toml + CHANGELOG), docs site (iniox.github.io, tracks main) used for prose/examples only. Docs-site staleness found and recorded in matugen.md Disagreements (installed wins): {{mode}} is lowercase not Dark/Light (fixed 3.1.0 #201), no 'scheme' template variable in the 4.2.0 context, [config.custom_keywords] absent. Task premise '--rw/-r reload watch' does not exist in any version (CHANGELOG 0.8.3-4.2.0 has no watch feature); -r is --resize-filter. Template count: 23 registry entries / 21 files (task + INVENTORY.md:40 say 20; stale count noted in matugen.md, INVENTORY left untouched per scope). make lint ok. ./tests/run.sh green: 75 files, 1154 passed, 0 failed (same baseline as task 138, 2026-12-17). Nothing committed (git-ignored docs only).
