# wf-recorder reference

Verified 2026-12-17 against the installed **wf-recorder 0.6.0-3**
(`pacman -Q wf-recorder`; `wf-recorder --version` prints `wf-recorder
0.6.0`). The task expected 0.6.0-2; the package moved to pkgrel -3
with the same upstream 0.6.0 (noted 2026-12-17).

Sources, by trust order when they disagree:

- **help**: `wf-recorder --help` output, run 2026-12-17 in the
  sandbox.
- **man**: `man wf-recorder(1)` (host; Mdocdate 2022-07-30 — older
  than 0.6.0 but it documents the 0.6 option set including `-B`,
  `-C`, `-P`, `--audio-backend`, `-y`; wording disagreements resolved
  by help/source).
- **source**: upstream tag `v0.6.0` (matches the installed package;
  Arch 0.6.0-3 builds from the same tag), files `src/main.cpp`,
  `src/audio.cpp`, `meson.build`, `meson_options.txt`,
  `config.h.in`, fetched 2026-12-17 from
  `raw.githubusercontent.com/ammen99/wf-recorder/v0.6.0/`.
- **readme**: `/usr/share/doc/wf-recorder/README.md` (packaged;
  `diff` against upstream `v0.6.0/README.md` 2026-12-17: identical).
  Upstream: https://github.com/ammen99/wf-recorder (`pacman -Si`).
- **repo**: `modules/recorder/module.conf`,
  `modules/recorder/.local/bin/record.sh`,
  `modules/recorder/.config/hypr/recorder.lua`, `tests/record.sh`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What wf-recorder is

- Screen recorder for wlroots-based compositors — specifically those
  supporting `wlr-screencopy-v1` and `xdg-output` (Hyprland
  qualifies). Captures via `wlr-screencopy`, encodes via `ffmpeg`;
  dependencies `ffmpeg`, `wayland-client`, `wayland-protocols`.
  `[readme; man DESCRIPTION]`
- Simplest form: run `wf-recorder`, stop with `Ctrl+C` (SIGINT);
  creates `recording.mp4` in the current directory with the default
  codec. `[man; help]`
- Default video codec: **libx264** (meson `default_codec` build
  option; README). `[readme | 0.6.0-3 | 2026-12-17]`

## Options

Full list from help + man (0.6.0); video first, then audio.

### Video

| Option | Meaning |
|---|---|
| `-f, --file <filename.ext>` | output file; format decided by the extension (must be an ffmpeg muxer — `ffmpeg -muxers`); unknown extension = command fails |
| `-o, --output <name>` | record one output (monitor) by name; with multiple outputs and no `-o`, wf-recorder prompts for a selection on stdin |
| `-L, --list-output` | list available outputs |
| `-g, --geometry <geom>` | record a region, format `"x,y WxH"` |
| `-c, --codec <codec>` | video codec (ffmpeg encoders, `ffmpeg -encoders`); GIF output supported |
| `-p, --codec-param <opt>=<val>` | codec parameter; repeatable (`-p a=1 -p b=2`) |
| `-m, --muxer <muxer>` | force the output format instead of detecting from the extension |
| `-x, --pixel-format <fmt>` | output pixel format (`ffmpeg -pix_fmts`) |
| `-F, --filter <string>` | ffmpeg filter string; man: VAAPI requires `scale_vaapi=format=nv12:out_range=full` to work (help example shows `scale_vaapi=format=nv12`) |
| `-r, --framerate <n>` | hard constant framerate; duplicates frames to reach it (CFR); solves FPS-limit issues of some encoders |
| `-D, --no-damage` | disable damage control: by default a new frame is requested only when the screen updates (much smaller file, variable refresh rate); with this flag frames are captured continuously |
| `-d, --device <dev>` | encoding device (e.g. VAAPI render node `/dev/dri/renderD128`). Some drivers report `rgb0` support for vaapi input but only support yuv — add `-x yuv420p` to convert in software first |
| `--no-dmabuf` | by default GPU buffers/copies are used with a GPU encoder; this disables the GPU copy and forces a CPU one (fixes issues on some systems) |
| `-b, --bframes <n>` | max B-frames; set 0 when the hardware does not support them |
| `-B, --buffrate <rate>` | tell the encoder the expected framerate; preserves VFR and solves FPS-limit issues of some encoders (e.g. svt-av1); set to the display framerate |
| `-y, --overwrite` | overwrite an existing output file without prompting (otherwise wf-recorder asks `Output file "..." exists. Overwrite? Y/n` on stdin) |
| `-l, --log` | log to the current terminal, debug purposes |
| `-h, --help`, `-v, --version` | |

`[help; man | 0.6.0-3 | 2026-12-17]`

### Audio

| Option | Meaning |
|---|---|
| `-a, --audio[=DEVICE]` | record audio; `DEVICE` optional — an audio source name, discoverable with `pactl list sources \| grep Name` (help wording). Single device: one `audio_source` parameter, a repeated `-a` overwrites it |
| `--audio-backend <name>` | audio backend, exact strings `pulse` or `pipewire` (`AudioReader::create` matches them); both are compiled into the Arch package (it depends on `libpulse` and `libpipewire`, `pacman -Qi` 2026-12-17). Default is a build-time choice: meson `default_audio_backend` (`auto` resolves to pulse when PulseAudio support is enabled, else pipewire) |
| `-C, --audio-codec <codec>` | audio codec (`ffmpeg -encoders`); build default `aac` (meson `default_audio_codec`) |
| `-P, --audio-codec-param <opt>=<val>` | audio codec parameter |
| `-R, --sample-rate <hz>` | audio sample rate; default 48000 (man; meson `default_audio_sample_rate`) |
| `-X, --sample-format <fmt>` | audio sample format (`ffmpeg -sample_fmts`) |

`[help; man | 0.6.0-3 | 2026-12-17]`

### Region selection with slurp

`-g` takes a static region; for interactive selection the man and
README both show slurp: `wf-recorder -g "$(slurp)"`. The repo's
region mode does exactly this. `[man EXAMPLES; readme; repo
record.sh]`

## Signals

- Graceful termination signals: **SIGTERM, SIGINT, SIGHUP**
  (`GRACEFUL_TERMINATION_SIGNALS[]`, `src/main.cpp:39`, registered
  with `signal()` at `:1381-1384`). The handler only sets
  `exit_main_loop = true` (`handle_graceful_termination`, `:736-739`).
  `[source v0.6.0 main.cpp | 0.6.0-3 | 2026-12-17]`
- The writer thread **blocks** those three signals
  (`pthread_sigmask`, `main.cpp:617-625`) and finalizes when
  `exit_main_loop` is set: it releases the audio reader (flushing
  remaining frames), then drops the `frame_writer`, whose destructor
  writes the muxer trailer (`main.cpp:726-733`). So on SIGINT the mp4
  is finalized **before** the process exits — a dead pid means a
  complete file. `[source v0.6.0 main.cpp | 0.6.0-3 | 2026-12-17]`
- SIGINT is what `Ctrl+C` sends (man: "Use Ctrl+C to stop"). The repo
  stops recordings with `kill -INT` and relies on this finalization.
  `[man; repo record.sh stop()]`

## Repo usage

- Module `recorder` (`modules/recorder/module.conf`): `PACKAGES=(wf-recorder
  slurp libpulse xdg-user-dirs)`, `SERVICES=()`, `REQUIRES=(hypr)`,
  `OPTIONAL=1`.
- `record.sh start|stop|toggle|status`
  (`modules/recorder/.local/bin/record.sh`) is the whole interface;
  keybind `SUPER + ALT + R` → `record.sh toggle`
  (`modules/recorder/.config/hypr/recorder.lua`, skipped when
  `~/.local/state/dotfiles/recorder.conf` contains `ENABLED=0`).
- Settings file `~/.config/dotfiles/record.conf` (written by the
  control center `record_page`; the capture-mode enum is shared by
  `record.sh`, `dotfiles-control-center` and `tests/record.sh`):
  `MODE` (region|monitor|window, default region), `AUDIO` (off|system|
  mic|both, default system), `FPS` (default 60), `NO_DMABUF` (default
  0), `OUTPUT` (output directory, `~` expanded; default
  `<videos>/Recordings` where videos = `$XDG_VIDEOS_DIR` if set and
  not `$HOME`, else `xdg-user-dir VIDEOS` if not `$HOME`, else
  `$HOME/Videos`).
- Capture modes → wf-recorder arguments:
  - **region**: `slurp` output passed as `-g "x,y WxH"`; empty output
    or Esc = "region selection cancelled".
  - **monitor**: `hyprctl monitors` parsed for names/descriptions,
    rofi `-dmenu -format i` picker, then the selected monitor's
    geometry line (`WxH@R at XxY`) becomes `-g`.
  - **window**: `hyprctl activewindow` `at:`/`size:` lines become
    `-g "x,y WxH"`.
  - `-o` is never passed (the `recorder_args` branch exists but
    `start()` leaves the output variable empty; monitor/window modes
    resolve geometry into `-g` instead). `[repo record.sh:240-259,
  261-329]`
- Audio modes → `-a`:
  - **system**: `pactl get-default-sink` → `-a<sink>.monitor` (the
    sink's monitor source), bare `-a` when pactl/sink missing.
  - **mic**: `pactl get-default-source` → `-a<source>`.
  - **both**: wf-recorder accepts only one audio device, so the
    script loads `module-null-sink` (`dotfiles-rec-combo`) plus two
    `module-loopback`s (sink monitor + mic → combo) and records
    `-a<combo>.monitor`; null-sink discards audio, so there is no
    feedback. Created module IDs are stored in the combo state file
    and unloaded on `stop` (leaving loopbacks loaded caused
    persistent microphone feedback). If the combo cannot be built,
    falls back to system audio; if a `both` recording dies within
    0.4 s of spawn, `start` retries once with system audio.
    `[repo record.sh audio_args/spawn/start/stop]`
- Fixed encoder arguments: `-c libx264rgb -p crf=23 -r "$FPS"
  --no-damage`, plus `--no-dmabuf` when `NO_DMABUF=1`. `libx264rgb`
  encodes RGB directly, avoiding the grey/washed-out look from
  RGB→YUV range mismatch (TV 16-235 vs PC 0-255); the script notes
  the VAAPI alternative `-c h264_vaapi -d /dev/dri/renderD128 -p
  color_range=full`. `[repo record.sh recorder_args comment]`
- Output file: `<dir>/rec-YYYYMMDD-HHMMSS.mp4` (timestamp avoids the
  overwrite prompt). State lives in `$XDG_RUNTIME_DIR/dotfiles-record.d`
  (0700, refused when foreign): `pid` (pid + file, two lines), `log`
  (wf-recorder stdout+stderr; one fresh log per recording, command
  line appended per attempt), `combo` (module IDs).
- `stop()` sends SIGINT and waits up to 5 s (50 × 0.1 s); a survivor
  means the take is **not** saved — state files are kept so a later
  stop can retry, and the script says so. `status` prints the file or
  `recording: off`. `[repo record.sh stop]`
- Tests: `tests/record.sh` (stub-based; shares the capture-mode enum
  with the control center). `[repo tests/record.sh]`

## Disagreements and gotchas

- **Help usage line vs reality**: help prints
  `Usage: wf-recorder [OPTION]... -f [FILE]...` as if `-f` were
  mandatory, but man says `-f` is optional (default `recording.mp4`
  in cwd). `[help; man | 0.6.0-3 | 2026-12-17]`
- **man page date is 2022** (Mdocdate 2022-07-30) yet it documents
  the 0.6 options; treat help/source as authoritative for exact
  wording, man for semantics. `[man header; help | 0.6.0-3 |
  2026-12-17]`
- **VFR by default**: without `-D`, output follows screen updates
  (variable refresh rate, smaller file). The repo always passes
  `-r FPS --no-damage` for constant-framerate captures.
  `[man; repo recorder_args]`
- **Existing file prompts on stdin** without `-y` — an automated
  caller would hang on the prompt; the repo avoids it with timestamped
  filenames and never passes `-y`. `[source main.cpp
  user_specified_overwrite; man -y; repo grep]`
- **One audio device only**: multi-source recording needs an external
  mix (the repo's null-sink combo); there is no built-in multi-`-a`.
  `[help; repo record.sh comment]`
- **SIGKILL loses the file**: only the graceful signals (SIGINT/
  SIGTERM/SIGHUP) trigger finalization; anything else leaves a broken
  mp4. `[source main.cpp | 0.6.0-3 | 2026-12-17]`
