# Qt5 apps get the matugen palette by default

Qt5 applications launched in the Hyprland session render with the default
palette: the session exports `QT_QPA_PLATFORMTHEME=qt6ct` (uwsm env.common),
which Qt5 ignores because it needs the `qt5ct` plugin. Only the `qt5-app`
wrapper sets `qt5ct`, and it is wired into exactly four .desktop files
(carla, carla-control, hardinfo2, rclone-browser). Any other Qt5 app — one
installed later, or launched from a terminal — misses the theme.

Goal: a Qt5 app started in the session picks up the matugen palette (qt5ct,
Fusion style, `Matugen.colors`) by default, with no regression for Qt6 (which
must keep `qt6ct`).

Found by the toolkit palette audit (task 114, follow-up #1); GTK4/GTK3/Qt6/KDE
were checked there and are fine, GTK2 is a separate legacy decision.

- [x] Investigate the mechanism against the real tools, not assumption: how
      qt5ct/qt6ct resolve as QPlatformTheme plugins, and whether Qt5 and Qt6
      can each be pointed at their plugin without a single shared
      `QT_QPA_PLATFORMTHEME` value (per-version env, a PATH wrapper that
      shadows the binary, or another supported hook). Verify with
      `qt5ct`/`qt6ct` docs/source and a real invocation before choosing.
- [x] Decide the mechanism; if there is a genuine design branch (e.g. wrapper
      for known apps vs a global hook), interview the user and record the
      decision here. — no branch: the global hook already exists (dual-key
      registration), decision recorded below.
- [x] Implement it so a Qt5 app launched outside the `qt5-app` wrapper still
      gets qt5ct + Fusion + Matugen.colors. — already true via the session
      value; pinned with a comment in uwsm/env.common.
- [x] Tests (stub pattern per tests/AGENTS.md): a Qt5 launch resolves the
      qt5ct platform theme / matugen palette, and the Qt6 path is unchanged;
      mutation check red-then-green. — tests/qt-theme.sh (live probes, guarded
      skip); mutation: env.common value -> qt6ct-mutated gave 2 FAIL
      (Qt5 #efefef default palette; Qt6 no libqt6ct.so), restored from a
      /tmp copy (diff-verified + trailing newline), re-run 2 PASS rc=0.
- [x] Update user-facing docs if they enumerate theming coverage
      (docs/system.md, theming module description). — neither enumerates
      per-toolkit coverage (docs/system.md has no toolkit section; modules.md
      is generated and generic), so no doc changes; env.common comment only.

---
date: 2026-12-20
commit: `32a27ce`
files: `modules/uwsm/env.common tests/qt-theme.sh`
check: Live: in the session, launch a Qt5 app OUTSIDE the qt5-app wrapper from a terminal (e.g. run 'qt5ct' itself or any other Qt5 program) and confirm it renders with the Fusion style and the matugen palette; also confirm the four wrapper apps (carla, carla-control, hardinfo2, rclone-browser) and a Qt6 app still theme as before. The mechanism is verified in the sandbox (plugin resolution + end-to-end palette), but the live session is the final proof.
done: User verified in the live session: a Qt5 app launched outside the qt5-app wrapper renders Fusion + the matugen palette; the four wrapper apps (carla, carla-control, hardinfo2, rclone-browser) and Qt6 apps theme as before.
notes: Split out of personal/todo/114-toolkit-palette-audit.md (follow-up #1).
  Audit verified GTK3/Qt6/KDE paths are wired and GTK4 was fixed in cb83820;
  the Qt5 default-palette gap is the only real defect left besides the GTK2
  legacy question.

  FINDINGS (2026-12-11, mechanism research, pre-implementation):

  - DEAD END, verified against Qt source (qguiapplication.cpp, tags v5.15.2
    and v6.6.3): QT_QPA_PLATFORMTHEME is NOT a list. The value is appended to
    themeNames as ONE element and passed verbatim to
    QPlatformThemeFactory::create(); no comma (or any) splitting. "qt6ct,qt5ct"
    would be looked up as a single plugin name, find nothing, and fall through
    to the platform integration's theme names, then the null theme — i.e. the
    default palette. It would also BREAK the currently-working Qt6 path, so do
    not try it. (QT_QPA_PLATFORM *is* a list — split on ';' with ':' args —
    which is where the comma-list intuition comes from; the theme var has no
    such support in either Qt5 or Qt6.)
  - Per-process overrides that DO exist (same source): the QT_QPA_PLATFORMTHEME
    env var (what qt5-app does) and the -platformtheme command-line argument
    (checked in the argv loop before init_platform). Both are per-process only;
    no global per-version routing mechanism found yet — that is the open design
    question of this task.
  - Sandbox gotcha: the ai-box $HOME is a stub (no ~/.config/gtk-3.0/, no
    qt5ct.conf/qt6ct.conf; ~/.config/qt5ct/ only has runtime colors/ qss/).
    Do NOT use live-config checks from the sandbox as evidence of a gap. Also
    headless PyQt5 tests are inconclusive for theme routing: with no theme
    plugin loaded, QStyleFactory.keys() puts qt5ct-style first on this system
    and QApplication picks it as fallback, so every QT_QPA_PLATFORMTHEME value
    (even garbage) prints STYLE=qt5ct-style. Verify mechanism claims against
    Qt source or the user's live session, not sandbox runs.

  FINDINGS (2026-12-14, mechanism verified against installed binaries,
  upstream sources and AUR package; sandbox offscreen runs):

  - THE GAP DOES NOT EXIST. The pinned packages register BOTH theme keys, so
    the global QT_QPA_PLATFORMTHEME=qt6ct already themes Qt5 apps:
    * qt5ct 1.8 upstream qt5ct.json: Keys=[qt5ct,qt6ct] (SourceForge tarball,
      the exact one qt5ct-kde builds; the shenanigans patch does NOT touch it).
    * qt6ct upstream (trialuser02/qt6ct) qt6ct.json: Keys=[qt6ct,qt5ct].
    * Installed libqt5ct.so / libqt6ct.so metadata dKeys agree (both names).
  - Behavioral proof (sandbox): Qt5 app (PyQt5, offscreen) with
    QT_QPA_PLATFORMTHEME=qt6ct maps /usr/lib/qt/plugins/platformthemes/
    libqt5ct.so (/proc/PID/maps) and gets qt5ct-style theme hints; Qt6 app
    (/usr/bin/qt6ct, offscreen) with the same value maps libqt6ct.so. A
    garbage value loads no theme plugin (control).
  - End-to-end palette proof: temp HOME, qt5ct.conf with custom_palette=true +
    color_scheme_path=<kde_scheme.colors template sed'd to #123456>, session
    value qt6ct -> app palette WINDOW/BASE/TEXT = #123456. Same with qt5ct
    value (wrapper). Garbage -> default palette (#efefef/fusion).
  - Audit-114's "Qt5 ignores qt6ct" was a docs-based inference, never observed
    live; it is false for qt5ct>=1.8 (dual keys upstream since then).
  - Why the -kde packages still matter for the palette: vanilla qt5ct parses
    color_scheme_path as ini ([ColorScheme]/active_colors); a KDE .colors file
    has no such keys -> fallback palette. qt5ct-kde's loadColorScheme routes
    *.colors through KColorScheme::createApplicationPalette (shenanigans
    patch). Repo qt5ct.conf points at Matugen.colors (KDE format, from the
    kde_scheme.colors template) — correct for qt5ct-kde; qt5ct/colors/
    matugen.conf (qt5ct-format template) is only a GUI-dropdown entry, the
    plugin never reads it.
  - Sandbox gotchas for future probes: (1) QStandardPaths
    writableLocation(ConfigLocation) ignores $HOME (getpwuid) — set
    XDG_CONFIG_HOME explicitly; (2) qt5ct applies the palette via a Queued-
    Connection applySettings — spin the event loop (QTimer+exec) before
    reading it; (3) QT_DEBUG_PLUGINS prints nothing on this Qt build — use
    /proc/PID/maps; (4) a .colors file in qt5ct ini format yields KColorScheme
    defaults (BreezeLight-ish #eff0f1), not the file's colors.
  - DECISION (no user interview needed — evidence-based, no design branch):
    keep QT_QPA_PLATFORMTHEME=qt6ct in uwsm env.common; document the dual-key
    mechanism there so nobody "fixes" it; pin it with a live-probe test
    (tests/qt-theme.sh, guarded skip when PyQt5/qt5ct/qt6ct missing). No
    routing code change. qt5-app wrapper + 4 .desktop files are redundant
    under dual-key but harmless — pre-existing, left untouched.
  - Docs: docs/system.md has no toolkit-coverage section and modules.md
    DESCRIPTION is generated/generic ("Unified GTK/Qt/KDE appearance") — the
    checklist's "if they enumerate coverage" condition is not met; no doc
    changes beyond the env.common comment.

  IMPLEMENTATION (2026-12-14):
  - modules/uwsm/env.common: comment above QT_QPA_PLATFORMTHEME=qt6ct
    documenting the dual-key mechanism (no value change).
  - tests/qt-theme.sh (new): reads the session value from env.common, renders
    the real kde_scheme.colors template to #123456 into a temp HOME, runs an
    offscreen PyQt5 probe (event-loop spin for the queued applySettings) and
    asserts the palette; runs qt6ct offscreen and asserts libqt6ct.so in
    /proc/PID/maps. Skips (pass) when PyQt5/qt5ct plugin/qt6ct missing.
    shellcheck -x clean.
  - Baseline: make lint ok; bash tests/qt-theme.sh 2 passed 0 failed;
    mutation red/green as above. make check: see next note.
  - Left untouched (pre-existing): qt5-app wrapper + 4 .desktop files —
    redundant under dual-key but harmless; user WIP modules/apps/
    home/.config/dolphinrc (not committed).
  - Live verification for the user (after ./install.sh): launch any Qt5 app
    outside the wrapper from a session terminal (e.g. qt5ct itself or any
    Qt5 program) and confirm it renders Fusion + the matugen palette; the
    qt5-app wrapper apps must keep working.

  REVIEW + CHECKS (2026-12-14):
  - code-review (Standards + Spec, parallel read-only agents): no hard
    violations. Spec: Fusion not pinned by the test (minor vs the Goal) —
    addressed: the probe now also asserts style objectName qt5ct-style (the
    proxy wraps the configured Fusion style; Fusion itself is not observable
    through the proxy from Python). Standards: magic #123456 in 4 places —
    addressed: test_color variable. Duplicated env prefix (2x) judged
    acceptable. The qt5-app wrapper redundancy question — already recorded
    above (pre-existing, untouched).
  - Test updated after review; mutation re-run: env.common value ->
    qt6ct-mutated => red, 2 FAIL (Qt5: style 'fusion', palette '#efefef';
    Qt6: no libqt6ct.so), restored from a /tmp copy (diff-verified),
    green again: 2 PASS rc=0. shellcheck -x clean.
  - make lint ok. make check: lint ok, test ok, doctor ok, audit FAILED —
    PRE-EXISTING, not from this diff: scripts/audit.sh:133-142 monitor-name
    check scans the git-ignored docs/agents/tool-docs/hyprland.md (upstream-
    quoted DP-1/HEADLESS-2 examples). Split into personal/todo/
    155-audit-monitor-check-skip-agent-docs.md.
  - Commit: env.common comment + tests/qt-theme.sh only; user WIP
    modules/apps/home/.config/dolphinrc left uncommitted.
  RETRO FOLLOW-UP (2026-12-20): the getpwuid claim in the 2026-12-14 notes did not reproduce — QStandardPaths honors $HOME (probe: HOME=/tmp/... -> .../.config) and libqt5ct.so does not import getpwuid; yet a HOME-only controlled probe still misses the temp qt5ct.conf (style proxy loads, palette stays default #efefef), while HOME+XDG_CONFIG_HOME applies the scheme — keep both pins, mechanism unresolved. Sandbox probe gotchas + PyQt5 introspection dead ends (no QPluginLoader.metaData/QFactoryLoader, no plain Keys JSON in the .so, QT_DEBUG_PLUGINS silent) documented in docs/agents/tool-docs/gtk-theming.md (qt5ct/qt6ct section) + INDEX.md; tests/AGENTS.md Conventions gained the live-probe exception; tests/qt-theme.sh carries the isolation comment (7a28567). GTK/Qt docs already existed (gtk-theming.md, 2026-12-17) — no new task file.
