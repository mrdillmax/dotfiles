# Misc tools: jq, syncthing, vmtouch, stow, yay/paru reference

Cluster file covering the remaining CLI tools the repo invokes. Verified
2026-12-17 against the installed versions: **jq 1.8.2-1**, **syncthing
2.2.0-1**, **vmtouch 1.3.1-1**, **stow 2.4.1-1** (`pacman -Q`, task
notes); yay/paru are AUR helpers, not host packages here.

Sources, by trust order when they disagree:

- **man**: `man jq(1)`, `man syncthing(1)`, `man vmtouch(8)` (perl doc,
  2026-11-16), `man stow(8)` (GNU Stow 2.4.1, 2024-09-08), dumped
  2026-12-17.
- **help**: `jq --help`, `syncthing --help`, `vmtouch --help` (fails,
  see below), `stow --help`, run 2026-12-17.
- **repo**: `lib/install.sh`, `lib/firewall.sh`, `lib/system.sh`,
  `lib/common.sh`, `lib/packages.sh`, `lib/kernel.sh`, `lib/cursor.sh`,
  `lib/monitors.sh`, `bootstrap.sh`,
  `modules/ram-cache/.local/bin/ramcache`,
  `modules/rofi/.local/bin/dunst-history.sh`,
  `modules/lid/.local/bin/lid-handler.sh`,
  `modules/monitor-profiles/.local/bin/monitor-profiles.sh`,
  `modules/mouse-sensitivity/.local/bin/mouse-tune.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `modules/fish/.config/fish/config.fish`, psd.md (ramcache).

Stamp format: `[version | date | source]`, see `INDEX.md`. Stamps name the
tool they belong to, e.g. `[jq man | 1.8.2-1 | 2026-12-17]`.

## jq — commandline JSON processor

- `jq [options] <jq filter> [file...]`; the simplest filter `.` copies
  input to output. Applies the filter to each JSON input, prints results
  as JSON. `[jq help | 1.8.2-1 | 2026-12-17]`
- Output: `-r/--raw-output` (strings without quotes/escapes), `-j/--join-output`
  (implies -r, no newline), `--raw-output0`, `-c/--compact-output`,
  `-S/--sort-keys`, `-a/--ascii-output`, `--tab`/`--indent n` (max 7
  spaces), `--unbuffered`. `[jq help]`
- Input: `-n/--null-input`, `-R/--raw-input` (each line as string),
  `-s/--slurp` (whole input as one array), `--stream`, `--seq`.
  `[jq help]`
- **`-e/--exit-status`**: exit 0 when the last output value is neither
  false nor null, **1** when it is false or null, **4** when no valid
  result was ever produced. Without -e: 2 usage/system error, 3 program
  compile error, 0 ran fine. `halt_error` builtin also sets the status.
  `[jq man --exit-status | 1.8.2-1 | 2026-12-17]`
- Variables: `--arg name value` (string), `--argjson name value` (JSON),
  `--slurpfile`, `--rawfile`; positional via `--args`/`--jsonargs`;
  `$ARGS.named[]` / `$ARGS.positional[]`. `[jq help]`
- Repo usage — every call parses Hyprland or dunst JSON:
  - `lib/monitors.sh:71`: `hyprctl monitors -j | jq -r` → TSV rows for
    the monitor picker;
  - `monitor-profiles.sh:186,283`, `lid-handler.sh:63,213`: `jq -r`
    over `monitors -j` / `select(.disabled == true)`;
  - `mouse-tune.sh:590-596`: `hyprctl devices -j | jq -e`/`-r` touchpad
    detection;
  - `dotfiles-control-center:1161-1162`: `jq -r '.[].name'`;
  - `dunst-history.sh:22-34`: guards with `command -v jq`, validates the
    `dunstctl history` JSON with `jq -e .`, then extracts with `jq -r`
    (the history structure is documented in dunst.md).
  Guard pattern everywhere: `command -v jq ... || die "jq is not
  installed"`. jq ships in the hypr, mouse-sensitivity, and
  monitor-profiles module PACKAGES. `[repo grep jq]`

## syncthing — continuous file sync (service only)

- Commands: `serve` (default), `cli`, `browser` (open GUI then exit),
  `decrypt`, `device-id`, `generate`, `paths`, `upgrade`, `version`,
  `debug`, `install-completions`. Flags: `-C/--config` (`$STCONFDIR`),
  `-D/--data` (`$STDATADIR`), `-H/--home` (`$STHOMEDIR`).
  `[syncthing help | 2.2.0-1 | 2026-12-17]`
- Repo: no syncthing config ships — the user configures folders/devices
  through the GUI (`~/.config/syncthing`). The installer only:
  - `lib/firewall.sh:28-30` `firewall_rules` opens `22000/tcp` +
    `22000/udp` (ufw) when the `syncthing` binary exists;
  - `lib/firewall.sh:68-85` `enable_syncthing_user_service` enables the
    **package-provided** `syncthing.service` through the desktop user's
    systemd instance — directly when XDG_RUNTIME_DIR exists, else via
    `runuser -u <user> -- env XDG_RUNTIME_DIR=/run/user/<uid> systemctl
    --user enable --now`; otherwise warns with the manual command. Called
    from `lib/system.sh:676` (services component).
  `[repo lib/firewall.sh; lib/system.sh:676]`

## vmtouch — page cache touch/evict

- Portable file system cache diagnostics and control: opens files, maps
  them read-only with mmap(2), crawls directories recursively; with no
  options it only counts resident pages via mincore(2).
  `[vmtouch man DESCRIPTION | 1.3.1-1 | 2026-12-17]`
- Key options: `-t` touch (read a byte per page → page faults pull pages
  into the cache), `-e` evict (posix_fadvise POSIX_FADV_DONTNEED on
  Linux), `-l`/`-L` mlock/mlockall (blocks until killed; needs root for
  RLIMIT_MEMLOCK headroom), `-d` daemon mode (locking modes only),
  `-m <size>` max file size (default 500M), `-p <range>` partial map,
  `-f` follow symlinks, `-F` don't cross filesystems, `-i`/`-I` wildcard
  patterns (ignore/only), `-b <list>` batch list (`-` = stdin, `-0` =
  NUL-delimited), `-P <pidfile>`, `-v` verbose, `-q` quiet (success
  prints nothing; fatal errors one stderr line), `-h` double-count
  hardlinked copies. `[vmtouch man OPTIONS; help]`
- **No help flag**: `-h` means hardlink double-counting (man), and
  `vmtouch --help` fails with `invalid option -- '-'` (single-dash
  getopt; the usage text prints with the error) — same shape as
  grim/slurp. `[vmtouch help dump; man -h]`
- Freshness caveat: `-t` guarantees pages were brought in, but they may
  be evicted by the time vmtouch completes; `-e` pages may be read back
  in. Warming is best-effort. `[vmtouch man -t/-e notes]`
- Repo: `ramcache` `warm_path` measures the directory (`du -sb`), skips
  it above a MemAvailable-percentage limit, then runs
  `vmtouch -q -t "$path"`; `status` reports the vmtouch path or
  "missing". The psd integration (psd.conf ramcache keys, `run --`
  wrapper) is covered in psd.md. `[repo ramcache:66-79,97-101; psd.md]`

## stow — symlink farm manager (the installer's linker)

- GNU Stow 2.4.1: packages live in a **stow directory** (`-d DIR`,
  default cwd / `$STOW_DIR`), the **target directory** (`-t DIR`,
  default: parent of the stow directory). Actions: `-S` stow (default),
  `-D` delete (unstow), `-R` restow. Stow creates **relative symlinks
  only**. `[stow man OPTIONS | 2.4.1-1 | 2026-12-17]`
- **Tree folding**: by default stow folds a whole subtree into one
  directory symlink when the target dir is absent, and "splits open" a
  folded tree when another package needs part of it. `--no-folding`
  disables folding/refolding — **mandatory for this repo**: a rendered
  copy_file would otherwise write into the repo through a folded
  directory symlink. `[stow man INSTALLING PACKAGES; repo
  lib/install.sh:84-88]`
- **Conflicts abort everything**: on any conflict stow prints "All
  operations aborted." and exits rc=1 with the target untouched
  (verified, recorded in lib/install.sh) — so the installer's prepass
  backs up and clears every conflict before stowing. Stow "owns" only
  symlinks pointing into a package of the current stow directory; an
  **absolute** symlink is "not owned by stow" and aborts the whole run
  (verified) — the installer removes old absolute links first so stow
  recreates them relative. `[repo lib/install.sh:80-84,116-124; stow man
  "Stow will never delete anything that it doesn't own"]`
- `--ignore=REGEX`: ignore files **ending in** the Perl regex; stow
  matches every path and directory node it walks against the anchored
  form (verified in the stow 2.4.1 source — the repo's
  `stow_ignore_regex`/`stow_path_matches` mirror `qr{($regex)\z}`).
  `--defer`/`--override=REGEX` handle files already stowed to another
  package. `--adopt` moves existing target files **into** the package —
  never used here (would pull user files into the repo). `--dotfiles`
  maps `dot-` prefixes to `.`. `-n/--simulate`, `-v[=N]` verbosity 0-5.
  Resource files `.stowrc` + `~/.stowrc` prepend options (repeatable
  options append; `-D/-R/-S` and package names there are ignored).
  `[stow man OPTIONS/RESOURCE FILES; repo lib/install.sh:47-71,88-91]`
- Known bug: the empty-directory problem (unstowing one package removes
  a directory another package needs). Workaround per man: `.placeholder`
  file. `[stow man BUGS]`
- Repo: `lib/install.sh` `stow_module_files` runs one stow per module:
  `stow --no-folding "${ignore_args[@]}" -d "$DOTFILES_DIR/modules" -t
  "$REAL_HOME" "$name"`; dry-run never calls stow (the prepass output is
  the plan); real runs die without stow ("sudo pacman -S stow or
  re-run ./bootstrap.sh"). `bootstrap.sh` installs stow as a bootstrap
  prerequisite. `[repo lib/install.sh:93-161; bootstrap.sh:50]`

## yay / paru — AUR helpers

- The repo prefers **yay**, falls back to **paru** for AUR packages
  (official ones go through `sudo pacman -S --needed`); no helper →
  warn/die with manual install instructions. Same pattern in
  `lib/packages.sh:295-309`, `lib/kernel.sh:214-224`,
  `lib/cursor.sh:196-204`. `[repo grep yay lib/]`
- **yay-only GPG workaround**: `AUR_GPG_FLAGS=(--gpgflags "--keyserver
  hkps://keyserver.ubuntu.com --keyserver hkps://pgp.surf.nl")` — yay 13
  accepts `--pgpfetch` but never reads it; during a package build it
  imports the PKGBUILD's `validpgpkeys` from gpg's default keyserver,
  and some kernel build keys are not served there. The flags point gpg
  at servers that have them; the import happens once and later installs
  reuse the keyring. paru is invoked plain (`-S --needed`).
  `[repo lib/common.sh:71-77; lib/packages.sh:301-307; lib/kernel.sh:220-224]`
- `bootstrap.sh`: when neither paru nor yay exists, it offers to build
  **yay-bin** from the AUR as the invoking user (`git clone --depth=1
  https://aur.archlinux.org/yay-bin.git` + `makepkg -si --noconfirm`),
  never as root; `--no-aur` skips the step.
  `[bootstrap.sh:4,43,166-196]`
- fish aliases (`modules/fish/.config/fish/config.fish:64-83`): `ys`/
  `yss`/`yqs`/`yr` = yay -S/-Ss/-Qs/-Rns; `fu` = `yay -Syu; and yay -Yc`;
  `yay -Yc` orphans, `yay -Scc` cache clean. The `rmpkg` alias pipes
  `pacman -Qq` through fzf (see input-tools.md).
  `[repo fish config.fish]`
