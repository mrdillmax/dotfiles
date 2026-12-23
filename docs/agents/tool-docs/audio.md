# Audio controls reference (pactl, wpctl, playerctl)

Verified 2026-12-17 against the installed stack:

- **pipewire 1:1.6.12-1** and **pipewire-pulse 1:1.6.12-1**
  (`pacman -Q pipewire pipewire-pulse`) — media server and its
  PulseAudio replacement (catalog: "PulseAudio replacement").
- **wireplumber 0.5.21-1** — session manager; ships `wpctl` and
  `wpctl(1)` (`pacman -Qo /usr/bin/wpctl`).
- **libpulse 17.0+r134+g77d25a1e6-2** — ships `pactl` and `pactl(1)`
  (`pacman -Qo /usr/bin/pactl`); `pactl --version` answers
  "pactl 17.0-134-g77d25 / Compiled with libpulse 17.0.0".
- **playerctl 2.4.1-5** — MPRIS client (`playerctl --version` → v2.4.1;
  man page belongs to the same package).

Sources, by trust order when they disagree:

- **man**: `pactl(1)` (libpulse package), `wpctl(1)` (wireplumber
  package), `playerctl(1)` — host man pages, read 2026-12-17.
- **host**: `wpctl -h` (LC_ALL=C), `pactl --version`, `pacman -Qo`
  attribution of the binaries, 2026-12-17.
- **repo**: `modules/waybar/.config/waybar/config.jsonc` (pulseaudio
  modules, mpris module), `modules/osd/.config/hypr/osd.lua`,
  `modules/recorder/.local/bin/record.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`
  (`sound_page`), `tests/binds.sh`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: what the repo touches — default sink/source, volume/mute,
wpctl-vs-pactl equivalence, module load/unload for recording, playerctl
media control. Card profiles, stream routing and WirePlumber settings
are covered only where the repo uses them.

## The stack and who owns which binary

- pipewire is the media server; **pipewire-pulse replaces PulseAudio**
  and speaks the PulseAudio protocol, so `pactl` controls it like a
  PulseAudio server. **wireplumber** is the session manager (routing,
  device configuration, policies) and `wpctl` is its control CLI. `[INVENTORY
  audio stack; catalog.tsv pipewire-pulse row; man wpctl(1) | 2026-12-17]`
- **Attribution gotcha**: `pactl` belongs to the **libpulse** package,
  not to pipewire; `wpctl` belongs to **wireplumber**, not to pipewire.
  Both are pulled in by the pipewire stack but `pacman -Q pipewire`
  does not own them. `[host pacman -Qo | 17.0+r134+g77d25a1e6-2 /
  0.5.21-1 | 2026-12-17]`
- **Version gotcha**: `wpctl` has **no `--version` flag** — it errors
  with an unknown-option message (host locale: "Невідомий параметр
  --version") and prints usage. Use `pacman -Q wireplumber`. `[host
  wpctl --version | wireplumber 0.5.21-1 | 2026-12-17]`

## Default sink and source

- `pactl get-default-sink` / `get-default-source`: print the symbolic
  name of the current default sink/source. `pactl set-default-sink
  SINK` / `set-default-source SOURCE`: make the given sink/source
  (symbolic name or numeric index) the default; the special name
  `@NONE@` unsets the user-defined default and returns to priority-based
  selection. `[man pactl(1) | libpulse 17.0+r134 | 2026-12-17]`
- `wpctl set-default ID`: set the default node of its kind for new
  auto-connected streams. The selection is **remembered across
  restarts** (default-nodes state file) and outranks WirePlumber's
  automatic priority-based selection; `wpctl clear-default [ID]`
  forgets it (ID 0-2 = Audio/Sink, Audio/Source, Video/Source settings
  slots; no ID clears all). A saved selection is why a configured
  priority can appear to have no effect. `[man wpctl(1) | wireplumber
  0.5.21-1 | 2026-12-17]`
- record.sh resolves the recording targets with
  `pactl get-default-sink` / `pactl get-default-source` and falls back
  to wf-recorder's default device (`-a` with no argument) when the
  query comes back empty or pactl is missing. `[repo record.sh
  audio_args]`

## Volume and mute

### pactl

- `pactl get-sink-volume SINK` / `set-sink-volume SINK VOLUME [...]`,
  `get-source-volume` / `set-source-volume`: VOLUME is an integer
  (e.g. 16384), a linear factor (0.4), a percentage (10%, 100%) or a
  decibel value (0dB, 20dB). A spec that **starts** with `+` or `-` is
  a relative adjustment (`+5%`, `-10%`). One value affects all
  channels; multiple values must match the channel count. `[man
  pactl(1) | libpulse 17.0+r134 | 2026-12-17]`
- `pactl get-sink-mute SINK` / `set-sink-mute SINK 1|0|toggle`,
  `get-source-mute` / `set-source-mute SOURCE 1|0|toggle`. `[man
  pactl(1) | libpulse 17.0+r134 | 2026-12-17]`
- Special target names: `@DEFAULT_SINK@`, `@DEFAULT_SOURCE@`,
  `@DEFAULT_MONITOR@`. `[man pactl(1) COMMANDS | libpulse 17.0+r134 |
  2026-12-17]`

### wpctl

- `wpctl get-volume ID`: current volume level and mute state. `wpctl
  set-volume ID VOL[%][-|+] [-p|--pid] [-l LIMIT|--limit LIMIT]`:
  `VOL` absolute float (1.0 = 100%), `VOL%` percentage, `VOL+`/`VOL-`
  increase/decrease by value, `VOL%+`/`VOL%-` by percentage; `-p`
  treats ID as a PID and affects all its nodes; `-l` caps the final
  volume. `[man wpctl(1) | wireplumber 0.5.21-1 | 2026-12-17]`
- `wpctl set-mute ID 1|0|toggle [-p|--pid]`. `[man wpctl(1) |
  wireplumber 0.5.21-1 | 2026-12-17]`
- Special identifiers (resolved at runtime to node IDs):
  `@DEFAULT_SINK@`, `@DEFAULT_AUDIO_SINK@`, `@DEFAULT_SOURCE@`,
  `@DEFAULT_AUDIO_SOURCE@`, `@DEFAULT_VIDEO_SOURCE@`. The short and
  `AUDIO`-prefixed sink/source forms are **both valid**; the repo uses
  the `@DEFAULT_AUDIO_*` forms. `[man wpctl(1) SPECIAL IDENTIFIERS |
  wireplumber 0.5.21-1 | 2026-12-17; repo waybar config.jsonc]`
- Exit codes: 0 success, 1 general error, 2 could not connect to
  PipeWire, 3 command-specific error (e.g. object not found). `[man
  wpctl(1) EXIT STATUS | wireplumber 0.5.21-1 | 2026-12-17]`

### wpctl ↔ pactl equivalence

The sign position differs — **wpctl appends** the sign (`5%+`),
**pactl prefixes** it (`+5%`):

| Action | wpctl | pactl |
|---|---|---|
| Sink volume +5% | `set-volume @DEFAULT_AUDIO_SINK@ 5%+` | `set-sink-volume @DEFAULT_SINK@ +5%` |
| Sink mute toggle | `set-mute @DEFAULT_AUDIO_SINK@ toggle` | `set-sink-mute @DEFAULT_SINK@ toggle` |
| Source volume −1% | `set-volume @DEFAULT_AUDIO_SOURCE@ 1%-` | `set-source-volume @DEFAULT_SOURCE@ -1%` |
| Source mute toggle | `set-mute @DEFAULT_AUDIO_SOURCE@ toggle` | `set-source-mute @DEFAULT_SOURCE@ toggle` |
| Default sink | `set-default <node-id>` | `set-default-sink <name>` |
| Default source | `set-default <node-id>` | `set-default-source <name>` |
| Forget defaults | `clear-default` | `set-default-sink @NONE@` / `set-default-source @NONE@` |
| Device profile | `get-profile <dev>` / `set-profile <dev> <idx>` | `list cards` / `set-card-profile <card> <profile>` |

`[man wpctl(1), man pactl(1) | 2026-12-17]`

## Listing and inspection

- `pactl list [short] [TYPE]`: dump loaded modules, sinks, sources,
  streams, etc. TYPE ∈ modules, sinks, sources, sink-inputs,
  source-outputs, clients, samples, cards; `short` gives tabular output
  for scripts. `pactl info`: server info. `pactl subscribe`: event
  stream — pactl does not exit, it waits for new events. `[man
  pactl(1) | libpulse 17.0+r134 | 2026-12-17]`
- `wpctl status [-k|--nick] [-n|--name]`: hierarchical view of devices,
  sinks, sources, filters, streams (nicknames/names instead of
  descriptions). `wpctl list [audio|video] [devices|sinks|sources]`:
  machine-readable list, tab-separated fields — object ID, name, media
  type/object type, and a `*` marker for the current default. `wpctl
  inspect ID [-r|--referenced] [-a|--associated]`: all properties of an
  object. `[man wpctl(1) | wireplumber 0.5.21-1 | 2026-12-17]`

## Modules (record.sh combo-sink pattern)

- `pactl load-module NAME [ARGUMENTS ...]`: load a module, prints the
  numeric module ID to stdout; `pactl unload-module ID|NAME`: unload by
  index or all instances by name. `[man pactl(1) | libpulse 17.0+r134
  | 2026-12-17]`
- record.sh "both" mode (wf-recorder takes only one `-a`): load
  `module-null-sink` (`sink_name=dotfiles-rec-combo`,
  `sink_properties=device.description="Recording+Combo"` — a null sink
  discards audio, so nothing plays back through the speakers and there
  is no feedback), then two `module-loopback`s routing
  `<default-sink>.monitor` and the default source into it, and records
  `dotfiles-rec-combo.monitor`. All three module IDs are written to the
  `combo` file in the `dotfiles-record.d` runtime dir and unloaded on
  stop — leftover loopbacks were the cause of persistent microphone
  feedback after recording. `[repo record.sh audio_args/stop;
  wf-recorder.md]`

## playerctl (MPRIS media control)

- Commands: `status`, `play`, `pause`, `play-pause`, `stop`, `next`,
  `previous`, `position [OFFSET[+|-]]` (seconds; seek from start or
  relative), `volume [LEVEL[+|-]]` (0.0–1.0 scale), `metadata [KEY]`,
  `open URI`, `shuffle [On|Off|Toggle]`, `loop [None|Track|Playlist]`.
  **The previous-track command is `previous` — there is no `prev`
  alias.** `[man playerctl(1) | playerctl 2.4.1-5 | 2026-12-17]`
- Options: `-a/--all-players`, `-F/--follow` (block, re-print on
  change), `-f/--format FORMAT`, `-i/--ignore-player NAME` (comma list),
  `-l/--list-all`, `-p/--player NAME` (comma list; `"name"` matches
  `"name"` and `"name.INSTANCE"`, `"%any"` matches any),
  `-s/--no-messages`, `-V/--version`. `[man playerctl(1) | playerctl
  2.4.1-5 | 2026-12-17]`
- **playerctld**: the companion daemon tracks media player activity;
  while it runs, playerctl commands act on the player with the most
  recent activity (`playerctld daemon` starts it). `[man playerctl(1)
  | playerctl 2.4.1-5 | 2026-12-17]`
- Format strings for `position`, `metadata`, `status`, `volume`:
  `{{playerName}}`, `{{position}}` (microseconds), `{{status}}`,
  `{{volume}}` (0.0–1.0), plus every metadata property (album, artist,
  title — `xesam:` variants also set). Helpers: `lc()`, `uc()`,
  `markup_escape()`, `default(str1, str2)`, `duration(time)` (µs →
  hh:mm:ss, only for `position` or `mpris:length`). `[man playerctl(1)
  Format Strings | playerctl 2.4.1-5 | 2026-12-17]`

## Repo usage

- **waybar volume modules** (`config.jsonc`): `pulseaudio#output`
  on-click `wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle`;
  `pulseaudio#input` on-click `wpctl set-mute @DEFAULT_AUDIO_SOURCE@
  toggle` plus on-scroll-up/down `wpctl set-volume
  @DEFAULT_AUDIO_SOURCE@ 1%+` / `1%-`. Note: only the *input* module
  defines scroll binds, although the group comment says "scrolling
  changes it" — output volume has no scroll handler (found 2026-12-17,
  not fixed here). `[repo waybar config.jsonc]`
- **waybar mpris module**: built-in MPRIS module following the active
  player through playerctld; the playerctl package is a waybar
  dependency and D-Bus-activates playerctld on first use. Built-in
  clicks: left = play/pause, middle = previous, right = next — no
  on-click overrides, no playerctl CLI calls. The module hides itself
  while no player is around and does not handle scroll events. `[repo
  waybar config.jsonc mpris comment]`
- **Volume OSD** (`osd.lua`): XF86AudioRaiseVolume/LowerVolume/Mute and
  XF86AudioMicMute run `swayosd-client --output-volume raise|lower|
  mute-toggle` / `--input-volume mute-toggle` — swayosd, not pactl or
  wpctl, is the keybind path. swayosd-client's `--playerctl` flag
  drives MPRIS directly and accepts both `prev` and `previous`
  (upstream `src/actions/mpris.rs`: `"prev" | "previous" => Ok(Prev)`;
  see `swayosd.md`). `[repo osd.lua; upstream SwayOSD mpris.rs |
  2026-12-17]`
- **No shipped playerctl CLI calls**: the only `playerctl` occurrence
  outside waybar's mpris comment is a synthetic fixture in
  `tests/binds.sh` (a temp `osd.lua` bind used to test `--delete`), not
  a shipped config. `[repo grep, 2026-12-17]`
- **control-center sound page** (`sound_page`): GUI mixer first —
  pavucontrol, then pavucontrol-qt (launched via setsid); fallback
  `wpctl status` or `pactl info` in a held terminal; notification when
  no audio tool exists. `[repo control-center]`
