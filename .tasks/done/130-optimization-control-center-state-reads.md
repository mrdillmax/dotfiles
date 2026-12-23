# Optimization: control-center state reads vs module state formats

Cluster F of the 058 dedup split (personal/repo-optimization-inventory.md
§C). dotfiles-control-center (2337 lines) re-implements state reads
(idle_load_state, nightlight_label, idle page values, ...) that mirror
the state files and formats of idle-tune.sh, nightlight.sh and
gamemode.sh — a coupling risk when a module format changes, though not
copy-paste duplication.

- [x] Inventory which control-center functions read module state directly
      and compare each against the module's own reader (field names,
      defaults, file locations)
- [x] Decide: route the reads through the module scripts' CLI output,
      share a format helper, or keep the copies. Keep a copy only where
      merging would break self-containment or add indirection for no
      gain — say why in the notes and commit message (058 keep-rule;
      sourcing module executables would be exactly that kind of
      indirection unless they expose a clean machine-readable mode)
- [x] The control-center contract must stay green BEFORE and AFTER (058
      scope rule): tests/control-center.sh and tests/control-center-rofi.sh
      — they assert the pages and the tuner writes (follow_mouse,
      sensitivity), and task 123 depends on that contract
- [x] Affected tasks: 113 (rofi workspace layout editor) and 115 (Qt5
      matugen palette) build on dotfiles-control-center — if this task
      moves, renames or removes anything they build on, add a note to
      those task files describing what moved (user rule, 058)
- [x] make lint; code-review; commit; move to unverified

Notes: split from 058 on 2026-12-12 after the user confirmed the scope.
Independent of 125-129 (different file); run last among the dedup
clusters — it is the largest surface and the other tasks may change
module state formats it mirrors. If 130 changes how state is read, 121's
monitor-layout entry (not yet wired) should hear about it via a note.

---
date: 2026-12-20
commit: `a450ed9`
files: `modules/control-center/home/.local/bin/dotfiles-control-center`
check: Comment-only diff, behavior unchanged. After ./install.sh open the control center and confirm the Features page rows (idle, night light, game mode, float mode) and the Idle/Night light configuration pages still render their labels and values exactly as before.
done: User verified live 2026-12-20: Features page rows (idle, night light, game mode, float mode) and the Idle/Night light configuration pages render labels and values as before. Comment-only diff, behavior unchanged; contract green before and after (control-center.sh 94/0, control-center-rofi.sh 20/0).
notes: 2026-12-16: pointer from 129 (cluster B inventory, mechanically verified). No shared state-format helper exists to reuse: the module state readers are per-module formats (TSV kv in gamemode/hypr-float, TSV 4-column monitor rows in lid, KEY=VALUE with validation in nightlight/idle-tune/theme-menu, PID file in record, managed Lua block in mouse-tune) — 129 dropped the state-helper duplication as not real; the only identical pair is gamemode/hypr-float (128 keep-copies). 129's verdict for the bin-script boilerplate around them (die/ok/warn/info/have/require_session/trim across 18 scripts): keep the copies — a shared installed prelude dangles under per-module uninstall (lib/uninstall.sh:89-113) and the owner/guards/tests exceed the ~60 lines saved. Your 'share a format helper' option would therefore be a new mechanism, not an existing one; 'keep the copies' is the established precedent.

  INVENTORY (2026-12-16, autonomous run; every CC state read vs the module's
  own reader, field names/defaults/locations compared line by line):

  - nightlight (nightlight_label, nightlight_page, nightlight_temp_page):
    ALREADY routed through `nightlight.sh get KEY` — the clean machine-readable
    mode the task names. The inventory's claim that nightlight_label mirrors
    the state file is stale. No change.
  - idle (idle_label, idle_load_state, idle_toggle post-read): mirrors
    idle-tune.sh load_state/write_state — same 9 keys, same defaults
    (150/300/330/900, 300/600/660/1800), same ^[0-9]+$ validation, same
    file (idle.conf, ENABLED=0 = off). VERDICT keep-copies: idle-tune.sh has
    no getter; its `status` is a human multi-line format, so parsing it swaps
    the coupling from the documented state file (the "Source of truth" the
    rendered config names) to display output, plus a subprocess and more parse
    code per render; a `get KEY` would need 9 subprocesses per page loop and a
    dump mode is a new module interface. idle_toggle's fallback (direct sed
    when idle-tune.sh is missing) needs file-level knowledge anyway, so the CC
    cannot drop file reads entirely. Mirror is display-only: worst case on a
    format change is a page showing defaults.
  - gamemode (gamemode_label) / float (float_label): file-existence check =
    the modules' own state semantics (gamemode.sh/hypr-float.sh write the
    state on enable, rm on disable; their toggle keys off `[[ -r $STATE_FILE ]]`).
    VERDICT keep-copies: routing via `status` would add a subprocess to answer
    "does the file exist?"; float_label's comment already documents the pair.
  - feature_state/feature_set_state (osd, emoji, recorder, greeter,
    lid-feature, workspaces-plugin): CC-OWNED files; the readers are the
    Hyprland lua guards (`^ENABLED=0`, e.g. modules/osd/.../osd.lua), not
    module scripts. VERDICT keep-copies: nothing to route through; one-line
    format pinned by the feature_state/feature_flip round-trip tests.
  - record (record_config_values, record_save): record.conf is CC-OWNED —
    record.sh's header says "written by the control center" — and record.sh
    documents the shared capture-mode enum with a sync requirement. Defaults
    match (region/system/60/empty). VERDICT keep-copies (ownership documented
    in record.sh). SIDE FINDING: record.sh also reads NO_DMABUF, which the CC
    never shows or writes, so record_save silently drops a hand-set
    NO_DMABUF=1 — pre-existing, out of scope; todo task filed.
  - theme (wallpaper_current_image, theme_accent_page): the accent page is
    ALREADY routed through `theme-menu.sh --print`. wallpaper_current_image
    reads the single `wallpaper=` key from theme.conf plus the legacy
    wallpaper.path mirror. VERDICT keep-copies: --print prints the whole
    config, the wallpaper.path fallback is needed anyway (the Style page does
    not gate on theme-menu.sh; only wallpaper_apply does), so routing adds a
    subprocess and keeps the fallback. SIDE OBSERVATION (pre-existing,
    display-only): theme_accent_page parses only --print (theme.conf), while
    wallpaper_current_image also reads wallpaper.path — with theme.conf absent
    and wallpaper.path set, the Style page marks the current wallpaper but the
    Accent page says "choose a wallpaper first".
  - follow_mouse_current: hyprctl getoption (live session), not module state.
    Out of scope.

  DECISION: keep every copy; no read changes routing; no shared helper (129's
  precedent — it would be a new mechanism). No moves/renames/removals, so
  tasks 113/115 need no note (their surfaces — ws_* editor, env.common — are
  untouched) and 121's monitor-layout entry reads no module state (it runs
  dotfiles-monitor-layout.sh in a terminal). The keep rationale lands as
  comments at the uncommented mirror sites (idle_label, idle_load_state,
  gamemode_label) and in the commit message (058 keep-rule).
  Contract baseline BEFORE edits: tests/control-center.sh 94/0,
  tests/control-center-rofi.sh 20/0.

  REVIEW + FINAL CHECKS (2026-12-16):
  - code-review (Standards + Spec, parallel read-only agents): spec-compliant,
    no hard violations. Both axes independently flagged the same comment
    inaccuracy — "the same keys" overstated the mirror (idle-tune's
    load_state reads nine keys incl. ENABLED; idle_load_state reads the
    eight numeric ones, ENABLED is mirrored by idle_label's grep) — fixed to
    "the same eight numeric keys ... (idle_label reads the ENABLED flag
    separately)". The fourth comment site (idle_toggle's fallback) was
    accepted as covered by the recorded idle verdict; the commit message
    covers it. Open question from the Spec agent, judged below comment
    precision: gamemode.sh disable has one path that keeps the state file
    (empty captured values, gamemode.sh:243-247 — reachable only with a
    hand-crafted file); the comment describes the normal lifecycle, no
    caveat added.
  - All factual claims in the four comments were re-verified against source
    by the Standards agent (gates, defaults, validation, write/rm paths).
  - Contract AFTER edits: tests/control-center.sh 94/0,
    tests/control-center-rofi.sh 20/0 (identical to baseline); make lint ok.
  - Pre-existing nit noted, not in this diff: tests/control-center-rofi.sh
    lacks the executable bit (the only test file missing it; tests/run.sh
    invokes tests via `bash`, so the suite is unaffected — `chmod +x` is the
    whole fix).
  - Committed the control-center file only; user WIP modules/apps/home/
    .config/dolphinrc left uncommitted (same as 115's record).
