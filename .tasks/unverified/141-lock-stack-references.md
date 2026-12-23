# Tool docs: hyprlock, hypridle, hyprsunset references

Create three files per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add INDEX.md rows.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version. Installed version wins on disagreement; note it.

- [x] Verify versions (`pacman -Q hyprlock hypridle hyprsunset`; were
      0.9.8-1, 0.1.8-2, 0.4.0-3 on 2026-12-13); collect sources: man
      pages, `--help`, hyprwm wiki/repos.
- [x] `hyprlock.md`: lock screen config (conf.in template), input
      fields, commands; repo usage `modules/idle/.../hyprlock.conf.in`,
      matugen `hyprlock.conf` template, `lock-screen.sh`.
- [x] `hypridle.md`: listener/afteridle inhibitor syntax, commands;
      repo usage `modules/idle/.../hypridle.conf.in`, `idle-tune.sh`,
      `idle-dim.sh`.
- [x] `hyprsunset.md`: temperature/ gamma options, CLI; repo usage
      `modules/nightlight/` (nightlight.lua, nightlight.sh).
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/hyprlock.md docs/agents/tool-docs/hypridle.md docs/agents/tool-docs/hyprsunset.md docs/agents/tool-docs/INDEX.md`
check: 1) docs/agents/tool-docs/ містить hyprlock.md, hypridle.md, hyprsunset.md з хедерами 0.9.8-1 / 0.1.8-2 / 0.4.0-3;
    2) у INDEX.md розділ Index є рядки на hyprlock.md, hypridle.md, hyprsunset.md;
    3) spot-check: hyprlock.md — --grace лише CLI, SIGUSR1/SIGUSR2, <br/>; hypridle.md — condition_cmd/condition_retry + застереження про SIGUSR1; hyprsunset.md — IPC-гетери, немає on-switch у 0.4.0;
    4) personal/todo/160-idle-tune-sigusr1-reload.md існує.
notes: Depends on: 085 (layout + stamp format); shares sources with hyprland.md. Created 2026-12-13 from 085 split.
  2026-12-17 sources gathered: versions re-confirmed hyprlock 0.9.8-1 / hypridle 0.1.8-2 / hyprsunset 0.4.0-3 (pacman -Q + --version). No man pages shipped for these three (only hyprctl/Hyprland/hyprpicker have man). Sources: --help, tagged upstream sources (tags v0.9.8/v0.1.8/v0.4.0 match installed), wiki master raw md (hyprwm/hyprland-wiki master content/hypr-ecosystem/user/*.md). Findings: hypridle 0.1.8 DOES support condition_cmd/condition_retry (ConfigManager.cpp registers them; Hypridle.cpp runConditionCmd = /bin/sh -c runSync, exit 0 fires on-timeout) — the conf.in comment 'even if this hypridle build ignores condition_cmd' is defensive only. inhibit_sleep=2 auto-detect matches the literal 'hyprlock' in lock_cmd/before_sleep_cmd strings; repo lock_cmd is lock-screen.sh (no 'hyprlock' substring) so auto would fall back to mode 1 — repo pins inhibit_sleep=3 explicitly. hyprlock v0.9.8 has every wiki-master option; wiki-vs-code default mismatches (installed wins): background blur_size 8 (wiki 7), contrast 0.8917 (wiki 0.8916), vibrancy 0.1686 (wiki 0.1696); input-field dots_spacing 0.2 (wiki 0.15), font_family Sans (wiki Noto Sans), inner_color 0xDDDDDD (wiki rgba(200,200,200)), placeholder_text '<i>Input Password</i>' (wiki adds '...'), fail_text '<i>$FAIL</i>' (wiki adds ($ATTEMPTS)); shape rounding 0 (wiki -1); label text_align '' (wiki center). Code replaces '<br/>' exactly (wiki master claims '<br>'). SIGUSR1 unlock / SIGUSR2 force label update (update:<ms>:1|true) confirmed in core/hyprlock.cpp + IWidget.cpp. No config -> exit 1 (main.cpp resolveConfigPath). hyprsunset 0.4.0: NO on-switch option (wiki master newer); IPC gamma [+/-]N, temperature 1000-20000 (repo helper caps 1000..10000 — repo choice), identity [true|false], reset [temperature|gamma|identity], profile; -c/--config exists in code but not in --help; socket $XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.hyprsunset.sock; hyprctl has built-in 'hyprsunset' subcommand (man hyprctl + strings /usr/bin/hyprctl). Config optional (allowMissingConfig=true); profiles {time,temperature,gamma,identity}, max-gamma int 100.
  2026-12-17 progress: created hyprlock.md (373 r), hypridle.md (253 r), hyprsunset.md (219 r) + 7 INDEX.md rows. Sources: --help, upstream tagged sources (tags v0.9.8/v0.1.8/v0.4.0 == installed), wiki master raw md (hypr-ecosystem/user/*), man hyprctl + strings /usr/bin/hyprctl, host unit files (/usr/lib/systemd/user/hypr{idle,sunset}.service), repo files. No man pages exist for these three tools. Disagreements recorded (installed wins): hyprlock wiki-vs-code defaults (blur_size 8, dots_spacing 0.2, Sans, placeholder/fail text, shape rounding 0, text_align, check_color), <br/> not <br>, Ctrl+a clears buffer, grace CLI-only key-press (old wiki: mouse movement + general:grace); hypridle condition_cmd/condition_retry work in 0.1.8 (conf.in comment is defensive), inhibit_sleep=2 auto-detect misses wrapper lock_cmd (repo pins 3), NO signal handling in 0.1.8; hyprsunset no on-switch in 0.4.0 (wiki newer), -c/--config missing from --help, IPC getters exist (no-arg temperature/gamma/identity get reply values — repo comment 'no query' noted as disagreement), IPC temperature 1000-20000 vs repo cap 10000.
    2026-12-17 finding -> personal/todo/160-idle-tune-sigusr1-reload.md: idle-tune.sh reload_hypridle fallback 'pkill -USR1 -x hypridle' TERMINATES hypridle 0.1.8 (no sigaction in v0.1.8 source; SIGUSR1 default action Term per signal(7), man-pages 6.20, fetched 2026-12-17); only fires when hypridle.service is absent/inactive.
    2026-12-17 finding: todo/156 (audit exclusion for tool-docs) looks stale — scripts/audit.sh already excludes docs/ by path (commit 6df0c0c, task 133, 2026-12-16); re-verify before acting on 156.
    2026-12-17 checks: make lint ok; ./tests/run.sh 75 files, 1154 passed, 0 failed (baseline green). Empty diff (docs/agents/ git-ignored; only pre-existing user edit modules/apps/.config/dolphinrc dirty, untouched) -> review subagents skipped per workflow; self-verification: all three files re-read whole; every version-specific claim checked against tagged sources fetched 2026-12-17; fixed during review: grace key-press-only (no pointer check in onKey), $LAYOUT[...] semantics from replaceAllLayout, shadowable list without background, SIGUSR1 citation, socket-path fallback wording, catalog columns. Non-ASCII limited to em/en dashes (house style, existing files match).
