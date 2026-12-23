# Clipboard: wl-copy/wl-paste, cliphist, wl-clip-persist reference

Cluster file covering the Wayland clipboard stack the repo invokes.
Verified 2026-12-17 against the installed versions: **wl-clipboard
1:2.3.0-1**, **cliphist 1:0.7.0-2**, **wl-clip-persist-git
0.5.0.r0.ge26fde0-1** (`pacman -Q`).

Sources, by trust order when they disagree:

- **man**: `man wl-copy(1)` / `man wl-paste(1)` — one shared man page
  WL-CLIPBOARD(1), Mdocdate 2026-03-22; the two files are identical
  (`diff` 2026-12-17).
- **help**: `cliphist --help`, `wl-clip-persist --help`,
  `wl-copy --help`, run 2026-12-17 in the sandbox.
- **source**: cliphist v0.7.0 tag, `cliphist.go` (the whole tool is
  one file), fetched 2026-12-17 from
  `raw.githubusercontent.com/sentriz/cliphist/v0.7.0/`; wl-clipboard
  v2.3.0 tag, `src/wl-paste.c`, same day.
- **upstream readme**: `sentriz/cliphist` `readme.md` (master) and
  `Linus789/wl-clip-persist` `README.md`, fetched 2026-12-17. Where
  the master readme describes features absent from the installed
  versions, the installed version wins and the gap is noted.
  wl-clip-persist `src/main.rs` is byte-identical between the v0.5.0
  tag and main (md5 match 2026-12-17), so main-branch readings apply
  to the installed git package.
- **repo**: `modules/autostart/.local/bin/autostart.sh` (watchers +
  persist daemon), `modules/rofi/.local/bin/clipboard-menu.sh`
  (history picker), `modules/hypr/.config/hypr/hyprland.lua:149`
  (bind), `modules/hypr/module.conf` (PACKAGES).

Stamp format: `[version | date | source]`, see `INDEX.md`. Stamps name
the tool they belong to, e.g. `[wl-clipboard man | 1:2.3.0-1 |
2026-12-17]`.

## wl-copy / wl-paste — clipboard access from the shell

- `wl-copy` copies text arguments or stdin to the Wayland clipboard;
  `wl-paste` pastes clipboard content to stdout. MIME type inference:
  wl-copy runs `xdg-mime(1)` on the data; wl-paste picks a type from
  the offered MIME types plus the extension of the file it writes to.
  Explicit `--type` overrides both.
  `[wl-clipboard man DESCRIPTION | 1:2.3.0-1 | 2026-12-17]`
- Options shared by both: `-p/--primary` (primary selection instead
  of the regular clipboard), `-t/--type mime/type`, `-s/--seat`
  (multi-seat; pointless on a single-seat system), `-v/--version`,
  `-h/--help`. `[wl-clipboard man OPTIONS]`
- wl-copy only: `-o/--paste-once` (serve one paste then exit —
  clipboard effectively clears; breaks XWayland paste targets),
  `-f/--foreground` (default: fork and serve in background),
  `-c/--clear` (clear the clipboard without copying),
  `-n/--trim-newline` (drop the input's trailing newline),
  `--sensitive` (hint that data is secret; sets
  `CLIPBOARD_STATE=sensitive`). `[wl-clipboard man OPTIONS]`
- wl-paste only: `-n/--no-newline` (don't append a newline; automatic
  for non-text types and `--watch`), `-l/--list-types` (print offered
  MIME types instead of pasting), `-w/--watch command...` (run the
  command on every clipboard change, data on its stdin; requires the
  wlroots data-control protocol — Hyprland qualifies).
  `[wl-clipboard man OPTIONS]`
- `CLIPBOARD_STATE` env var set for `--watch` children: `data`
  (normal), `nil` (empty clipboard, stdin = /dev/null), `clear`
  (explicit clear; currently never actually set by wl-clipboard),
  `sensitive` (set when the MIME list contains
  `x-kde-passwordManagerHint`). Protocol values: data/nil/clear/
  sensitive. `[wl-clipboard man ENVIRONMENT; source v2.3.0
  wl-paste.c:202]`
- `--` stops option parsing (copy text starting with `-`:
  `wl-copy -- --long`). `[wl-clipboard man OPTIONS/EXAMPLES]`
- The repo's autostart runs two watchers, one per MIME type:
  `wl-paste --type text --watch cliphist store` and
  `wl-paste --type image --watch cliphist store`.
  `[repo autostart.sh:35-36]`

## cliphist — clipboard history

- Go tool; no daemon of its own — `wl-paste --watch cliphist store`
  is the listener, one per session; selection is pure pipes
  (`cliphist list | <picker> | cliphist decode | wl-copy`).
  Supports text and raw image bytes; content preserved byte-for-byte.
  `[upstream readme | 1:0.7.0-2 | 2026-12-17]`
- Usage: `cliphist <store|list|decode|delete|delete-query|wipe|version>`
  with global flags **before** the subcommand.
  `[help | 1:0.7.0-2 | 2026-12-17]`
- Global flags and defaults: `-max-items 750`,
  `-max-dedupe-search 100` (how many recent items to scan for
  duplicates), `-min-store-length 0`, `-preview-width 100`,
  `-db-path` (default `$XDG_CACHE_HOME/cliphist/db`), `-config-path`
  (default `$XDG_CONFIG_HOME/cliphist/config`). Each is also settable
  via env var `CLIPHIST_<NAME>` (e.g. `CLIPHIST_MAX_ITEMS=100`) or a
  config file line `key value`; config is parsed after CLI flags.
  `[help; source v0.7.0 cliphist.go:57-64,66-67]`
- Config file: one `<key> <value>` per line, `#` comments allowed;
  repo ships none (defaults apply). `[upstream readme
  Configuration; repo grep]`
- `store`: reads all of stdin; silently skips input larger than 5 MB
  (`> 5*1e6`, hardcoded in 0.7.0 — there is no `-max-store-size`
  flag), skips whitespace-only input, enforces `-min-store-length`
  (counted in grapheme clusters), dedupes within the last
  `-max-dedupe-search` items, trims the DB to `-max-items`.
  `[source v0.7.0 cliphist.go:102-130]`
- `store` reacts to `CLIPBOARD_STATE` from wl-paste: `sensitive` =
  do nothing (item never stored), `clear` = **delete the last stored
  item** (deleteLast), anything else = store stdin.
  `[source v0.7.0 cliphist.go:69-76]`
- `list`: TSV `<id>\t<preview>`, newest first, preview truncated to
  `-preview-width` chars; no header. The numeric ID prefix is what
  `decode`/`delete` consume — pickers must pass the whole line
  through (or the picker's column trick, e.g. rofi
  `-display-columns 2`, still keeps the ID for decode only if the
  full line is returned; the repo's rofi call returns the full line).
  `[source v0.7.0 cliphist.go:189-222; upstream readme FAQ]`
- `decode`: reads `id[\t...]` lines from stdin (or one ID as argument:
  `cliphist decode ID`) and writes the raw stored bytes to stdout.
  Unknown ID = error `id N not found`. `[source v0.7.0
  cliphist.go:224-259]`
- `delete`: reads ID lines from stdin. `delete-query <text>`: deletes
  entries matching the query. `wipe`: empties the DB and compacts it
  (compaction is internal in 0.7.0 — there is no `compact`
  subcommand). `[source v0.7.0 cliphist.go:81-88,316-358]`
- `version`: prints `version\t<ver>` plus every flag's value.
  `[source v0.7.0 cliphist.go:87-92]`
- **Version gap vs upstream master**: the master readme documents
  `list -fields`, `CLIPBOARD_TYPE` handling (needs wl-clipboard PR
  #297, merged after v2.3.0), `-max-store-size`, a `compact`
  subcommand, and `wipe -older-than`. None of these exist in the
  installed cliphist 0.7.0 + wl-clipboard 2.3.0 pair — verified
  against the v0.7.0 source and the v2.3.0 `wl-paste.c` (only
  `CLIPBOARD_STATE` is set, never `CLIPBOARD_TYPE`). On this host,
  MIME typing happens at paste time: `decode | wl-copy` lets wl-copy
  infer the type via xdg-mime. `[source v0.7.0; source v2.3.0
  wl-paste.c | 1:0.7.0-2, 1:2.3.0-1 | 2026-12-17]`

## wl-clip-persist — clipboard survives the source app

- Keeps a copy of every selection in memory and re-offers it, so
  closing the source application does not lose the clipboard.
  Compositor needs `ext-data-control-v1` or
  `wlr-data-control-unstable-v1` (Hyprland: yes).
  `[upstream README | 0.5.0.r0.ge26fde0 | 2026-12-17]`
- Required flag: `-c/--clipboard <TYPE>` with values `regular`,
  `primary`, `both`. Upstream recommends **regular only**: primary
  mode breaks selection in some GTK apps (issue #3).
  `[help; upstream README]`
- `-w/--write-timeout <ms>` (default 3000): how long wl-clip-persist
  waits to hand data to a receiving client before dropping it (limits
  memory). `[help; upstream README]`
- Filters for which selection events get persisted:
  `-e/--ignore-event-on-error` (only handle events with no read
  error), `-l/--selection-size-limit <bytes>` (skip oversized
  events), `-f/--all-mime-type-regex <REGEX>` (handle only events
  where **all** offered MIME types match; e.g.
  `'(?i)^(?!image/).+'` skips image offers,
  `'^(?!x-kde-passwordManagerHint).+'` skips password-manager
  offers). Skipped events still paste while the source app lives.
  `[help; upstream README]`
- Reconnect behavior after a Wayland error: `--reconnect-tries`
  accepts a number or `inf`; the default **0 disables reconnecting**
  — an IO error or a removed data-control global then logs and exits
  1. With `1..` or `inf` the tool reconnects; with a number N it
  exits 1 after N failed reconnect attempts. A first connection
  failure at startup always exits 1, and a missing
  data-control-manager global (compositor without the protocol)
  exits 1 too. `--reconnect-delay <ms>` (default 100) spaces the
  tries; 0 makes them immediate. `[source main.rs run(); help;
  upstream README | 0.5.0.r0.ge26fde0 | 2026-12-17]`
- `--disable-timestamps` for log output (systemd-style timestamps).
  Log level via `RUST_LOG` (note: `trace` prints the first ~30 bytes
  of clipboard text). `[help; upstream README]`
- The repo runs `wl-clip-persist --clipboard regular` from
  autostart (under `uwsm app --`), no extra options.
  `[repo autostart.sh:37]`

## Repo usage

- Autostart (`modules/autostart/.local/bin/autostart.sh:35-37`), all
  wrapped in `uwsm app --`:
  - `wl-paste --type text --watch cliphist store` (entry
    `cliphist-text`)
  - `wl-paste --type image --watch cliphist store` (entry
    `cliphist-image`)
  - `wl-clip-persist --clipboard regular` (entry `wl-clip-persist`)
- History picker `modules/rofi/.local/bin/clipboard-menu.sh`, bound
  to `SUPER + V` (`modules/hypr/.config/hypr/hyprland.lua:149`):
  `cliphist list | rofi -dmenu` (launcher.rasi theme, placeholder
  "Clipboard"), then `printf '%s' "$entry" | cliphist decode |
  wl-copy`. Missing cliphist or wl-copy → rofi error message instead.
- dunst-history.sh copies the selected notification body with plain
  `wl-copy` (no cliphist involvement).
- `modules/hypr/module.conf` PACKAGES installs wl-clipboard,
  cliphist, wl-clip-persist-git.

## Disagreements and gotchas

- **One shared man page**: wl-copy and wl-paste share WL-CLIPBOARD(1);
  option lists mix both tools — check the "(for wl-copy)"/"(for
  wl-paste)" markers. `[man | 1:2.3.0-1 | 2026-12-17]`
- **GTK 3 copies CR LF**: wl-clipboard does not fix GTK 3's `\r\n`
  line endings; workaround per man: pipe wl-paste through dos2unix.
  `[wl-clipboard man BUGS]`
- **`--paste-once` breaks XWayland paste** and multi-paste clients;
  man says so explicitly. `[wl-clipboard man -o]`
- **cliphist `clear` handling deletes the previous item**: on
  `CLIPBOARD_STATE=clear` cliphist 0.7.0 removes the last stored
  entry rather than ignoring it. `[source v0.7.0 cliphist.go:72-74]`
- **5 MB cap is silent**: oversized copies are dropped without error
  in 0.7.0. `[source v0.7.0 cliphist.go:107]`
- **wl-paste --watch needs data-control**: on compositors without
  wlroots data-control (or ext-data-control), wl-clipboard falls back
  to a tiny transparent popup surface that can flash or hang
  (man BUGS); cliphist watchers depend on --watch. Hyprland supports
  the protocol, so the repo setup is unaffected.
  `[wl-clipboard man -w/BUGS]`
- **No CLIPBOARD_TYPE on this host**: the two autostart watchers
  differ only in `--type`; cliphist 0.7.0 stores raw bytes and does
  not record MIME metadata, so `decode | wl-copy` re-infers the type.
  `[source v0.7.0; source v2.3.0 | 2026-12-17]`
