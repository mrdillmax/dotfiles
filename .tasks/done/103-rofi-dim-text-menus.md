# rofi: dim text in binds-cheatsheet table and control-center error messages

Two rofi menus render their text dim/washed-out on the live machine
(user report 2026-12-10, photos):

1. `binds-cheatsheet.sh --rofi` table (launcher.rasi, `-markup-rows`,
   rows wrapped in `<span font='JetBrainsMono Nerd Font 13'>…</span>`):
   light-gray text, low contrast on the menu background.
2. Control Center -> Keybinds -> "Check broken binds"
   (`message "$(binds-cheatsheet.sh --broken)"` -> `rofi -e`): the two
   `switch:on/off:Lid Switch -> lid-handler.sh not found` lines render
   dim gray.

This is a repeat of the old bug fixed in `8f0ff5e` ("Rofi 2.x paints
element-text white unless the theme says otherwise") — that fix added
`element-text { text-color: inherit; }` to control-center.rasi and
launcher.rasi, and both themes still carry it, so something regressed
or a second mechanism is at play.

- [x] Reproduce/diagnose on the live machine (needs user input or a
      read-only bind-mount of the live paths): rofi version
      (`rofi --version`), the generated `~/.config/rofi/colors.rasi`
      (are the hex values sane?), and whether the main launcher menu
      (SUPER+R / drun) is dim too — that separates "theme/colors" from
      "markup spans" from "-e widget".
- [x] Candidate causes to check, in order:
      a) `rofi -e` renders through the `error-message` widget, which
         control-center.rasi does not style (only `message`/`textbox`,
         and message()'s -theme-str only overrides those two); the
         8f0ff5e theme-str in dotfiles-control-center may not cover
         `-e` at all.
      b) `-markup-rows` + `<span font=…>` without a color attribute
         resets the foreground to rofi's default instead of the theme
         text-color (would explain menu 1 but not menu 2).
      c) rofi upgrade changed `text-color: inherit` semantics or the
         default again (regression of 8f0ff5e).
- [x] Fix, verify live (user screenshots), `make lint` + tests, commit,
      move to unverified.

---
date: 2026-12-14
commit: `a1594d4 317ba35`
files: `modules/control-center/home/.config/rofi/control-center.rasi modules/control-center/home/.local/bin/dotfiles-control-center tests/configs.sh tests/control-center-rofi.sh`
check: After ./install.sh: Control Center -> Keybinds -> 'Free key combinations' and 'Check broken binds' open as a scrollable list that stays on screen (no rows cut off at the top/bottom), with dark background and bright text.
done: Verified live: both Keybinds dialogs show dark surfaces with bright text and stay on screen as a scrollable list.
notes: Photos: menu 1 = full binds table (SUPER+F1…F12, SHIFT rows);
       menu 2 = two Lid Switch broken-bind lines, pill on dark desktop.
       Relevant sources: modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh
       (print_rofi ~line 586, --broken ~line 492),
       modules/control-center/home/.local/bin/dotfiles-control-center
       (message() ~line 253, Keybinds page ~line 375),
       modules/rofi/home/.config/rofi/launcher.rasi,
       modules/control-center/home/.config/rofi/control-center.rasi.
       History: 8f0ff5e fix(rofi) white rows; fc3e481 added markup rows.
       Findings (sandbox, rofi 2.1.2-1 Arch, matugen 4.2.0):
       - rofi 2.1.2 `-theme` resets the theme; the default theme is NOT merged
         (verified with `rofi -no-config -theme ... -dump-theme` and with
         `-config config.rasi -theme ...`): launcher dump is 169 lines, no
         default `element alternate.normal`, no default textbox color leak.
       - error dialog structure in 2.1.2 is window > error-message(box) >
         textbox named "textbox" (source/view.c rofi_view_error_dialog), so
         control-center.rasi's `textbox { text-color: @on-surface }` and the
         message() `-theme-str textbox` override should both hit it.
       - launcher.rasi resolves element-text text-color:inherit ->
         element text-color @on-surface; `rofi -dump-theme` shows both
         (element base + normal.normal) as var(on-surface). Odd rows use
         `alternate.normal` (listview.c: (index & 1) == 0 ? NORMAL : ALT),
         which falls back to base `element` (no alternate rule in launcher):
         still @on-surface.
       - matugen 4.2.0 with repo rofi.rasi template yields
         surface #141218, on-surface #e6e0e9 (dark mode default; contrast
         ~14:1). The template is not stale.
       - Contents of the live ~/.config/rofi/colors.rasi and live rofi
         output are not readable from ai-box (sandbox $HOME is separate).
         Need user facts before choosing a fix.

       User answers (2026-12-13):
       - rofi 2.1.2-dirty, matugen 4.2.0; live colors.rasi:
         surface #0e1513, on-surface #dde4e1, on-surface-variant #bec9c6,
         outline #899390 (dark palette, sane).
       - ~/.config/rofi holds symlinks to the repo themes + a real
         colors.rasi (24 entries, 1373 bytes).
       - Probe 1 `rofi -no-config -theme launcher.rasi -dmenu -markup-rows`
         renders correctly: dark window, teal selected row, red span.
         Theme + import + markup rows are fine.
       - Probe 2 `-theme control-center.rasi -e "hello error"`: LIGHT pill,
         light-gray text (the reported bug), text = @on-surface.
       - Probe 3 `-no-config -e "hello error"` (default theme): light cream
         pill, dark text — readable.
       - Probe 1 (binds table) also shows the light panel: only the two
         `rofi -e` dialogs are affected, both rofi-menu paths are fine.

       Correction of the first guess: nothing "falls back to a light
       default" inside the error dialog. Root cause in rofi 2.1.2 source
       (source/widgets/widget.c, widget_draw):
       `cairo_set_source_rgba(d, 1.0, 1.0, 1.0, 1.0);` runs right before
       `rofi_theme_get_color(wid, "background-color", d)`, so any widget
       whose background-color never resolves is filled **opaque white**.
       rofi's default theme hides this with a global `background-color:
       transparent` (doc/default_theme.rasi), but `-theme` calls
       rofi_theme_reset() and the default theme is not merged in. Every
       shipped theme therefore has to style each box it can show;
       control-center.rasi styles every widget except `error-message`, so
       the `rofi -e` dialog (window > error-message > textbox, view.c
       rofi_view_error_dialog) paints that box white while the textbox
       paints light-gray @on-surface text -> "dim gray text". launcher.rasi
       and powermenu.rasi already style error-message, which is why probe 1
       is correct.

       Answered by the user: the dim screenshots are the free-binds and
       broken-binds dialogs — both `message()` -> `rofi -e`, i.e. exactly
       the path this fix targets. "View binds" (`--rofi` dmenu table) was
       never affected (probe 1 renders it correctly).

       Plan:
       1. control-center.rasi: add an `error-message` rule (padding, border
          0, background-color @surface, text-color @on-surface), mirroring
          the rule powermenu.rasi/launcher.rasi already carry.
       2. tests/configs.sh: guard the invariant for all shipped themes —
          every modules/*/home/.config/rofi/*.rasi except config.rasi must
          style error-message with a background-color. Mutation check: drop
          the new rule, expect red, restore, expect green.
       3. make lint + ./tests/run.sh configs control-center-rofi, commit,
          move to unverified; live check is the user's next install.

       Implemented and checked:
       - control-center.rasi: added the error-message rule (12px padding,
         border 0, @surface background, @on-surface text), mirroring
         powermenu.rasi/launcher.rasi.
       - tests/configs.sh: new invariant "every rofi theme styles
         error-message" over modules/*/home/.config/rofi/*.rasi (config.rasi
         skipped). Mutation check: removed the new rule with a perl range
         delete, verified the file lost 12 lines, test went red
         ("themes without an error-message background: control-center.rasi",
         10 passed/1 failed); restored from the copy in /tmp/opencode and it
         went green again (11 passed/0 failed).
       - rofi -no-config -theme ... -dump-theme resolves the new block to
         var(surface)/var(on-surface) — theme still parses.
       - make lint: ok. ./tests/run.sh configs control-center-rofi:
         28 passed, 0 failed.

       Reviews: Spec axis clean (no missing/partial requirements, no scope
       creep, nothing wrong). One question raised: the sed guard matches a
       selector at column 0 only, so a future `window, error-message {`
       would trip it red. Kept as-is — fail-safe, and the guard's audience
       is the four themes this repo ships, all of which use the plain
       selector form.
       Standards axis: no hard violations; four judgement calls taken —
       trimmed the duplicated mechanism text to the test comment plus a
       pointer in the rasi, renamed unchecked -> unstyled, extended the
       tests/configs.sh header, and noted why config.rasi is skipped. The
       test now also fails when find returns no theme, so a broken glob
       cannot pass silently. Mutation check re-run after those edits:
       red (10 passed/1 failed) -> green (11 passed/0 failed).
       Unrelated pre-existing working-tree change left untouched and out of
       the commit: modules/apps/home/.config/dolphinrc (+[Search] What).

       Second live check (user screenshot 2026-12-14, task moved back to
       doing): the pills are dark with bright text, so a1594d4 works, but the
       free-binds dialog is taller than the screen. rofi_view_error_dialog
       sizes the window to the content and never scrolls (2.1.2
       source/wayland/view.c: wayland_rofi_view_calculate_window_height
       returns widget_get_desired_height(main_window) unless the theme sets
       `height`), so a ~40-row -e message runs off both edges.

       Fix: message() now sends multi-line output through rofi_pick (dmenu),
       which bounds the list (lines: 14, fixed-height once there are more
       rows) and scrolls; one-line messages keep the -e pill. Only the two
       Keybinds rows (broken/free binds) are multi-line, so nothing else
       changes. tests/control-center-rofi.sh: new case "message feeds
       multi-line output to dmenu" asserts no `-e` in the rofi log and that
       the rows reached stdin. Mutation check: deleted the four-line branch
       -> FAIL (log shows `-e first line second line`, 17 passed/1 failed);
       restored from /tmp/opencode/cc.bak -> 18 passed/0 failed. make lint
       ok, shellcheck -x clean on both files.
  Live check after a1594d4: the pills are dark with bright text, but the free-binds dialog is taller than the screen (user screenshot 2026-12-14). rofi_view_error_dialog sizes the window to the content (wayland/view.c wayland_rofi_view_calculate_window_height returns widget_get_desired_height unless the theme sets height), and -e never scrolls, so a 40-row list runs off both edges. Same message() function, so continue here.
