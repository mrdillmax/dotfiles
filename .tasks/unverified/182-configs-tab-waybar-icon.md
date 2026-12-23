# control-center: dedicated Configs tab and a rendering Waybar icon

User report (2026-12-19, screenshot of the Configuration page):

- The Waybar row renders as tofu: its glyph U+F889 exists in no
  installed font (scanned in task 173 notes, personal/unverified/173-
  control-center-per-app-config-sections.md).
- The per-app config rows sit directly in the Configuration tab mixed
  with the system rows; the user wants them in their own top-level tab.

Decisions (interview 2026-12-19):

- New top-level tab named "Configs", placed right after Configuration.
- The 7 per-app rows (Hyprland, Waybar, Rofi, Kitty, Dunst, Fish,
  Matugen) move into it; Configuration keeps the system rows.
- Tide moves into the Fish section (user answer: "7 рядків і [Tide] в
  fish"): a "Tide configure" row inside the Fish app section running
  tide_configure; the standalone Tide row leaves Configuration.
  Interpretation of the answer — confirm with the user at pickup.
- Supersedes task 173's placement decision ("inside the Configuration
  tab — no separate top-level menu"); 173 stays otherwise as shipped.

Facts (checked 2026-12-19 against the working tree):

- Top-level tabs: control_center_pages
  (modules/control-center/.local/bin/dotfiles-control-center:3072-3074),
  icon array :3078 (index-aligned with the page list), dispatch
  :3089-3099 (Docs Menu Features Style Configuration Install Uninstall
  Update Power).
- configuration_page :2670; the app rows :2717-2724 (Tide f120,
  Hyprland f359, Waybar f889, Rofi f002, Kitty f489, Dunst f0f3,
  Fish EE41, Matugen f1fc); dispatch :2749-2754 (Tide ->
  tide_configure with ensure_config_dep; apps -> app_config_page).
- app_config_page :2424 takes the app name as argument.
- Menu page Show/Hide Waybar row: menu_page :871 (glyph to re-check
  for the same tofu class).
- Tests pin the row sets: tests/control-center.sh:440 (label list),
  tests/control-center-rofi.sh:117 (app loop), :139 (Hyprland section).

- [ ] Add configs_page holding the 7 app rows; wire the top level:
      control_center_pages, the icon array (index-aligned), and the
      main_menu dispatch — "Configs" right after "Configuration".
- [ ] Remove the 7 app rows and the Tide row from configuration_page
      (specs and dispatch); Configuration keeps Sound..Mouse.
- [ ] Fish section: add a "Tide configure" row running tide_configure
      behind ensure_config_dep, keeping the current Tide dispatch
      behavior (:2749-2752).
- [ ] Waybar icon: replace \uf889 with a glyph verified present in the
      installed JetBrainsMono Nerd Font (cmap scan like task 173);
      re-check the Menu Show/Hide Waybar glyph (:871) for the same
      problem and fix it too if it is tofu.
- [ ] Red-first tests: the Configs page lists the 7 app rows;
      Configuration lists none of them and no Tide; the Fish section
      carries the Tide row; the Waybar row glyph exists in the font
      cmap. Update the pinned row sets (tests/control-center.sh:440,
      tests/control-center-rofi.sh:117). Mutation check on one new
      assertion.
- [ ] make lint + ./tests/run.sh control-center; property-level UI
      check (rofi hits the documented gamescope layer-shell gap,
      docs/agents/tool-docs/gamescope.md); code-review on the diff;
      commit in English; move to unverified with the live check:
      Control Center shows a Configs tab after Configuration; its rows
      open the app sections; Fish section runs tide configure; the
      Waybar row shows a real glyph.

---
date: 2026-12-21
commit: `e898f08`
files: `modules/control-center/.local/bin/dotfiles-control-center tests/control-center.sh tests/control-center-rofi.sh`
check: After ./install.sh: Control Center shows a Configs tab right after Configuration; its 7 rows open the app sections; the Fish section runs Tide configure; the Waybar row shows a real glyph (no tofu).
notes: Findings 2026-12-20 (task line numbers stale after a36068a/dd81315; anchors): configuration_page() :2665, app row specs :2712-2719 (Tide f120, Hyprland f359, Waybar f889, Rofi f002, Kitty f489, Dunst f0f3, Fish EE41, Matugen f1fc), Tide dispatch :2744-2747, app dispatch :2748-2749, control_center_pages() :3067-3069, icons array :3076 (raw PUA bytes + escapes), main_menu dispatch :3087-3098, menu_page() :856, app_config_page() :2419, tide_configure() :2403, config_check_cmd() :2514 (Tide->fish :2526), ensure_config_dep() :2534.
  Menu Show/Hide Waybar row uses raw U+F0C9 (fa-reorder; hexdump EF 83 89 in menu_page specs), NOT f889 — and f0c9 IS in the installed JetBrainsMono Nerd Font cmap (fresh scan 2026-12-20) -> not tofu, menu row untouched per task. 173's claim "menu glyph is f889" was wrong: \uf889 entered only configuration_page in 28cf004 (single diff line); raw f889 bytes never in file history (git log --all -S raw bytes: none); 173 log's "f0c9 = None" was their scan bug (rev.get(int) on a glyph-name-keyed dict).
  Icon decisions (cmap-verified against /usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf, 2026-12-20): Configs Waybar row -> U+F0C9 fa-reorder (same glyph as the menu waybar row; restores 173's menu-consistency intent with a real glyph); Configs tab icon -> U+F0AD fa-wrench (unused elsewhere in the script; escape form per the icons-array comment; edit the raw-byte array via python3). Configs at index 5 shifts Install..Power dispatch to 6..9. Decoded menu icons all present: Docs f02d fa-book, Menu f0c9 fa-reorder, Features f1de fa-sliders, Style f1fc fa-paintbrush, Configuration f013 fa-gear, Install f019 fa-download, Uninstall f1f8 fa-trash, Update f021 fa-refresh, Power f011 fa-power_off.
  Tide (autonomous decision from the interview answer "7 рядків і [Tide] в fish" + the task's own subtask): a "Tide configure" row (f120 fa-terminal, in cmap) inside the Fish app section; dispatch keeps ensure_config_dep "Tide" && tide_configure (config_check_cmd Tide->fish kept); the old standalone row's exit 0 is a Configuration-page artifact — section actions return to the page like every other section action. Pre-existing out-of-scope oddity: tide_configure() header and first if share one line (valid bash, lints clean) — left untouched.
  Test plan: control-center.sh :443 label list drops Tide; :2940-2957 app-row block moves to configs_page + a Configuration absence check; :2995-3007 files-only block keeps its no-reload property (comment fix: Fish gains the Tide row); rofi.sh :98 page loop gains configs_page + new main_menu index-5 test; new cmap test for the Waybar row glyph (python3+fontTools, command -v skip guard). No tests pin --help text; no control-center README; docs list no pages; the usage string gains "configs".
  Implementation done, green 2026-12-20: red-first confirmed (9 FAIL before impl, incl. the correct tofu red "the Waybar row glyph U+f889 is in no installed JetBrainsMono Nerd Font"); after impl ./tests/run.sh control-center 164 passed 0 failed (control-center.sh 133 + control-center-rofi.sh 31); make lint ok; tests/hyprtools.sh (the other file sourcing the script) 9 passed 0 failed.
  Test-side fixes found while greening: control_center_pages prints one page per line — the new ordering check must match with $'\n' separators (first version assumed spaces); the pinned page-count test (~:1511) said 9 pages — updated to 10 + grep -qx Configs.
  The icons-array insertion first corrupted the line (python entry-walk off by one + missing opening quote); repaired byte-exactly and verified: the icons line is byte-identical to HEAD + the intended " $'\\uf0ad'" insertion after entry 5, and all 10 codepoints decode (Configs=U+F0AD at index 5, raw PUA bytes intact).
  docs_links (Docs page) also carries a Waybar row with raw U+F0C9 — the third waybar row in the app; f0c9 is the de facto waybar glyph, reinforcing the Configs row choice.
  UI: rofi cannot be captured (documented gamescope layer-shell gap, docs/agents/tool-docs/gamescope.md) — property-level checks are the rofi test (rows + icon markup); the gap goes in the report per AGENTS.md.
  Mutation check: pending (Check subagent) — mutate configs_page Waybar spec f0c9->f889, expect the cmap test red.
  Mutation check (Check subagent): mutated configs_page Waybar spec f0c9->f889 -> RED, exactly one failure 'FAIL the Waybar row glyph U+f889 is in no installed JetBrainsMono Nerd Font (tofu, task 182)' (132 passed 1 failed, control-center.sh); restored from backup, cmp silent -> GREEN 133 passed 0 failed. git diff --stat after restore: only the task's three files (script 77, rofi test 26, control-center.sh 143 changed lines).
  Server restart during code-review: the Standards/Spec review subagents were launched but their reports were lost. Implementation, tests (164 green), lint and mutation check remain valid; re-running code-review now. Unrelated worktree change hosts/desktop/monitors.conf.sh (live monitor layout preset) is the user's - not part of this task, left unstaged.
  Server restart during code-review: the Standards/Spec review subagents had been launched but their reports were lost. Implementation, tests (164 green), lint and mutation check remain valid; re-running code-review now. Unrelated local edit hosts/desktop/monitors.conf.sh (user monitor layout) present in the worktree - not part of this task, will not be committed.
  Code-review (both axes, fresh subagents after the restart): Spec - satisfied, all 5 subtasks verified against the worktree (page order, icon index 5 = U+F0AD, dispatch shift, row moves, Tide gate, glyph cmap); Standards - clean, worst issue: the cmap test failed instead of skipping when no JetBrainsMono file is installed. Fix applied: python scan prints a 'no-font' marker when the glob finds nothing -> pass/skip branch (tests/AGENTS.md guard-skip convention), and the glob broadened from JetBrainsMonoNerdFont-Regular.ttf to JetBrainsMonoNerdFont*.ttf (48 variants on this host, f0c9 found). Skip branch verified by stubbed-glob run; real run still PASS 'the Waybar row glyph U+f0c9 is in the font cmap'; mutation result (f0c9->f889 red) unaffected (fail branch untouched). Pre-existing unrelated failure: 'generated preset' in control-center.sh fails ONLY with the user's uncommitted hosts/desktop/monitors.conf.sh edit present (test pins the shipped MON_COUNT=0 preset; the edit records MON_COUNT=2); with the HEAD preset the suite is 164/164 green. User's file restored byte-identical from backup.
