# fish reference

Verified 2026-12-17 against the installed **fish 4.9.3-1**
(`pacman -Q fish`; `fish --version` prints `fish, version 4.9.3`) and
**fisher 4.4.8-1** (`pacman -Q fisher`). Tide is not a pacman package:
the repo installs it through fisher from `fish_plugins`
(`ilancosman/tide@v6`).

Sources, by trust order when they disagree:

- **man**: the installed man pages — `man fish(1)` plus the
  per-command pages in `/usr/share/fish/man/man1/` (`abbr.1`,
  `fish_add_path.1`, `funcsave.1`, ...), shipped with 4.9.3-1.
  The per-command pages are not on the default `MANPATH` on this
  host (`man abbr` answers "no manual entry"); read them with
  `man -l /usr/share/fish/man/man1/<cmd>.1`. `[host 2026-12-17]`
- **docs**: the HTML docs shipped with the fish package,
  `/usr/share/doc/fish/` (`language.html` — variables, configuration
  files; `interactive.html`, `faq.html`, `tutorial.html`).
- **empirical**: commands run 2026-12-17 in a throwaway `$HOME` with
  stub conf.d/config.fish snippets: startup order, name dedup, sort
  order, abbr persistence. Redirect with `env -u XDG_CONFIG_HOME -u
  XDG_DATA_HOME HOME=<tmp> fish ...`: the agent environment exports
  both XDG vars at the real home, so overriding `HOME` alone still
  reads the real config (observed: stub snippets silently skipped).
  `[host 2026-12-17]`
- **fisher-src**: the installed fisher implementation,
  `/usr/share/fish/vendor_functions.d/fisher.fish` (4.4.8-1).
- **fisher-doc**: `/usr/share/doc/fisher/README.md` (4.4.8-1).
- **tide-wiki**: https://github.com/IlanCosman/tide/wiki/Configuration
  and the v6 tree (`conf.d/_tide_init.fish`), fetched 2026-12-17.
- **repo**: `modules/fish/`, `lib/system.sh`, `lib/install.sh`,
  `lib/uninstall.sh`, `tests/fish-autologin.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `docs/system.md` (what this repo actually configures).
- **144**: verified facts from task 144 notes
  (`.tasks/unverified/144-fish-reference.md`), 2026-12-17.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## Invoking fish

- Synopsis: `fish [OPTIONS] [FILE [ARG ...]]` or
  `fish [OPTIONS] [-c COMMAND [ARG ...]]`. Extra positional args after
  `-c COMMAND` become `$argv`. `[man fish(1)]`
- Key options: `-c/--command` (run commands instead of reading stdin),
  `-C/--init-command` (run after the configuration files but before
  `-c`), `-i/--interactive`, `-l/--login`, `-N/--no-config` (skip
  configuration files), `-n/--no-execute` (syntax check only),
  `-P/--private` (no history read/store), `-v/--version`.
  `[man fish(1)]`
- The exit status is generally the exit status of the last foreground
  command. `[man fish(1)]`
- Configuration files run on **every** fish startup, including plain
  non-interactive `fish -c 'true'` — gate interactive-only work with
  `status is-interactive` and login-only work with `status
  --is-login`. The repo's autologin block sits outside the
  `is-interactive` gate, so `tests/fish-autologin.sh` exercises it by
  running `fish -c 'true'`. `[docs language.html; empirical; repo]`
- `fish --version` output is `fish, version 4.9.3`; the control-center
  parses it with `awk '{print $3}'`. `[empirical; repo]`

## Startup files and load order

- Main file: `~/.config/fish/config.fish` (precisely
  `$XDG_CONFIG_HOME/fish/config.fish`, also `$__fish_config_dir`).
  `[docs language.html]`
- Configuration files run in this order `[docs language.html;
  empirical]`:
  1. `*.fish` snippets in `$__fish_config_dir/conf.d`
     (`~/.config/fish/conf.d/`),
  2. `*.fish` snippets in `$__fish_sysconf_dir/conf.d`
     (`/etc/fish/conf.d/`),
  3. snippet dirs under `$__fish_user_data_dir` — in practice
     `~/.local/share/fish/vendor_conf.d`,
  4. `fish/vendor_conf.d` in the `$XDG_DATA_DIRS` dirs
     (`/usr/local/share/fish/vendor_conf.d`,
     `/usr/share/fish/vendor_conf.d`; listed in
     `$__fish_vendor_confdirs`),
  5. system-wide `$__fish_sysconf_dir/config.fish`
     (`/etc/fish/config.fish`),
  6. user `~/.config/fish/config.fish`.
- Step 2's position comes from the shipped docs; the sandbox cannot
  write `/etc`, so it was not verified empirically. Steps 1, 3, 4 and
  6 were; step 5 exists but its position was only checked via the
  docs. `[empirical; docs; 144]`
- Snippets run in filename order sorted naturally ("01" sorts before
  "2"); `_` sorts after digits and before letters, so the repo's
  `conf.d/0-tide.fish` loads before fisher's
  `conf.d/_tide_init.fish`. `[docs; empirical]`
- If several snippet dirs hold the same filename, only the first
  executed wins — a user `conf.d/<name>.fish` shadows a
  `vendor_conf.d/<name>.fish` of the same name. This is how the repo's
  `conf.d/rustup.fish` replaces the system one, and
  `/etc/fish/config.fish` says the same ("files in conf.d can be
  overridden by the user"). `[empirical; repo; /etc/fish/config.fish]`
- The system ships `vendor_conf.d` snippets: `perlbin.fish`,
  `rustup.fish` (adds `/usr/lib/rustup/bin` to PATH on login via
  `status --is-login`), `vapoursynth.fish`. `[pacman -Ql fish;
  empirical 2026-12-17]`
- Vendor dirs are resolved at startup; changing
  `$__fish_vendor_confdirs` in a running fish does nothing.
  `[docs language.html]`

## Variables and scopes

- Four scopes: universal, global, function, local — set explicitly
  with `set -U`, `-g`, `-f`, `-l`. `[docs language.html]`
- Scope rules: an explicit scope is used as-is; without one, an
  existing variable of the smallest scope is modified; a new variable
  lands in function scope inside a function, else global. On read, the
  smallest-scoped variable of that name wins. `[docs language.html]`
- Universal variables are shared by all fish sessions of the user,
  persist across reboots, propagate instantly, and are stored in
  `~/.config/fish/fish_variables` (`SETUVAR name:value` lines, file
  header `# VERSION: 3.0`). Do not edit that file by hand — fish
  manages and may overwrite it. `[docs; observed on host 2026-12-17]`
- Do **not** append to universal variables in config.fish: the value
  grows with every shell startup. Set them once, from the command
  line. `[docs language.html]`
- `set -q NAME` tests existence without printing (used by the repo's
  `conf.d/0-tide.fish`); `set -e -U NAME` erases a universal variable
  (the repair in `0-tide.fish`). `[docs; repo]`
- `fish_greeting`: the interactive welcome message. Empty it
  (`set -U fish_greeting` / `set -g fish_greeting`) or define a
  `fish_greeting` function to suppress it; the repo does
  `set -g fish_greeting` inside the interactive block. `[docs faq +
  interactive; repo]`
- `fish_user_paths`: a list of dirs prepended to `PATH`, managed by
  `fish_add_path` (see below). `[docs language.html]`

## Functions and autoloading

- Define with `function NAME ... end`; `$argv` holds the arguments.
  Functions autoload on demand: fish looks for `NAME.fish` in the
  dirs of `$fish_function_path`, in order. `[docs; empirical]`
- `$fish_function_path` order on this host: `~/.config/fish/functions`
  (user, including fisher plugins), `/etc/fish/functions`,
  `~/.local/share/fish/vendor_functions.d`,
  `/usr/local/share/fish/vendor_functions.d`,
  `/usr/share/fish/vendor_functions.d`. User definitions shadow
  system/vendor ones. `[empirical 2026-12-17]`
- `funced NAME` edits a function in `$EDITOR`/`$VISUAL` and loads it;
  `funcsave NAME` writes it to `~/.config/fish/functions/NAME.fish`
  for current and future sessions. Caveat: because loading is
  on-demand, a saved function is **not** an event handler until run or
  sourced — put event handlers in a config file instead. `[man
  funcsave(1)]`
- The repo defines plain functions inside config.fish: `ex`
  (extract archive by extension) and `fc` (pacman/yay cache cleanup).
  `[repo]`

## Aliases and abbreviations

- `alias` is a function, not a builtin — it creates a function per
  alias. The repo's config.fish defines its aliases (`cat='bat'`,
  `cd='z'`, `find='fd'`, `grep='rg'`, `ls='eza --icons ...'`,
  pacman/yay shortcuts, `..`...`.....`) inside the `status
  is-interactive` block. `[docs tutorial; repo]`
- Abbreviations are managed by `abbr`: `abbr --add NAME [--position
  command|anywhere] [-r|--regex PATTERN] [-c|--command COMMAND]
  [--set-cursor] (--function FUNCTION | EXPANSION)`. The abbreviation
  expands when space or enter is pressed after the word; `ctrl-space`
  inserts a space without expanding. `[man abbr(1)]`
- Only typed-in commands expand abbreviations — never scripts.
  `[man abbr(1)]`
- Since 3.6.0 abbreviations are **not** persisted in universal
  variables anymore: `abbr --add` affects the session only, and old
  `_fish_abbr_*` variables are imported once (shown by `abbr` as
  `abbr -a -- foo bar # imported from a universal variable`). To keep
  them, add the `abbr --add` lines to config.fish or a conf.d file
  (`abbr > ~/.config/fish/conf.d/myabbrs.fish`); `abbr --erase` then
  removes the old variables. Verified empirically: no `_fish_abbr_*`
  variable appears after `abbr -a`. `[man abbr(1); empirical]`
- The repo uses no abbreviations (aliases + functions instead).
  `[repo; grep 2026-12-17]`

## fish_add_path

- `fish_add_path PATHS ...` adds dirs to `fish_user_paths` (default)
  or directly to `PATH` (`-P/--path`). Prepends by default (`-a`
  appends); dirs are realpath-normalized; existing entries are not
  duplicated (kept in place unless `-m/--move`). `[man
  fish_add_path(1)]`
- Safe to call repeatedly from config.fish; without `--path`/`-g`
  changes land in universal `fish_user_paths` and persist. With
  `--path`/`-g` they are global and must be restated in config.fish.
  `[man fish_add_path(1)]`
- The repo adds `$HOME/.local/bin` and `$HOME/.spicetify` at the end
  of config.fish, outside the interactive gate. `[repo]`

## Plugin management: fisher and fish_plugins

- fisher is a pure-fish plugin manager; here it ships as a pacman
  package (4.4.8-1), so the function lives at
  `/usr/share/fish/vendor_functions.d/fisher.fish` and needs no
  bootstrap. `[pacman -Q fisher; empirical]`
- `fisher install user/repo[@version]` (version = tag, branch, or
  commit); `fisher list`, `fisher update`, `fisher remove`.
  `[fisher-doc]`
- Plugins expand into `$fisher_path`, default `$__fish_config_dir`
  (`~/.config/fish`): files land in
  `~/.config/fish/{functions,themes,conf.d,completions}`. So plugin
  conf.d snippets load as ordinary user snippets, and plugin functions
  autoload from the user functions dir. `[fisher-src line 2,165]`
- `$__fish_config_dir/fish_plugins` is the declarative list: fisher
  rewrites it on every install/remove, and `fisher update` reads it
  and installs everything listed (a missing file with `update` is an
  error). Commit it to share the plugin set. `[fisher-src line
  4,35,220; fisher-doc]`
- Events: after installing/updating a plugin, fisher sources each
  installed `conf.d/<name>.fish` and emits `{name}_install` /
  `{name}_update` (basename of the snippet); on removal it emits
  `{name}_uninstall`. Plugins react with `function NAME
  --on-event EVENT` handlers. The installed plugin list is also kept
  in the universal variable `_fisher_plugins`. `[fisher-src line
  146,192,196-204]`
- Repo: `modules/fish/.config/fish/fish_plugins` pins
  `ilancosman/tide@v6`. `lib/install.sh` runs
  `fish -c 'fisher update'` when the fish module is selected (dry-run
  only logs the command; warns when fish or fisher is missing, and
  again when the update fails). `lib/uninstall.sh` does not remove
  fisher plugins: it tells the user to update `fish_plugins` and run
  `fish -c 'fisher update'`. `[repo]`

## Tide prompt

- Tide is installed by fisher from `fish_plugins`
  (`ilancosman/tide@v6`); it requires fish 4.9.3 and a Nerd Font.
  Manual install copies `{completions,conf.d,functions}` into
  `$__fish_config_dir` and emits `_tide_init_install`. `[tide-wiki
  README; repo fish_plugins]`
- Tide's configuration lives in **universal variables** named
  `tide_<section>_<var>` (e.g. `tide_git_icon`,
  `tide_cmd_duration_threshold`). Set them with `set --universal`
  from the command line or `set --global` in config.fish; the wizard
  `tide configure` writes them. Preset defaults live in
  `~/.config/fish/functions/tide/configure/configs`. `[tide-wiki
  Configuration]`
- Prompt sides are item lists: `tide_left_prompt_items` and
  `tide_right_prompt_items` (default for the `lean` preset: `pwd git
  newline character`; rainbow/classic: `pwd git newline`). Items
  include `character`, `cmd_duration`, `context`, `git`, `jobs`,
  `pwd`, `status`, `time`, `vi_mode`, plus language version items.
  `[tide-wiki Configuration]`
- Selected item variables: `tide_git_truncation_length` (default 24)
  and `tide_git_truncation_strategy` (empty default truncates the
  end of the branch name; `l` truncates the beginning); `tide_pwd_*`
  (icons, `markers` anchor list); `tide_cmd_duration_threshold`
  (default 3000 ms); per-item `color`/`bg_color`/`icon`. `[tide-wiki
  Configuration]`
- `conf.d/_tide_init.fish` (fisher-installed) registers event
  handlers: on install it seeds the `lean` preset (`_load_config
  lean`), sets `VIRTUAL_ENV_DISABLE_PROMPT`, and — if interactive —
  offers `tide configure`; on update it defaults
  `tide_jobs_number_threshold` to 1000; on uninstall it erases all
  `tide*` universal variables and functions. `[tide-wiki v6
  conf.d/_tide_init.fish]`
- Repo `conf.d/0-tide.fish` copies **no** prompt settings — a fresh
  fisher install seeds the lean preset, and `tide configure` owns the
  rest. The file only repairs damage: an older dotfiles version
  exported `fish_variables` through `string escape`, turning empty
  values into literal quotes (`''`), which made Tide run
  `string shorten -''m24` on every prompt. It erases the corrupted
  universal values (`tide_cmd_duration_icon`, `tide_git_icon`,
  `tide_git_truncation_strategy`, `tide_pwd_icon`,
  `tide_pwd_icon_home`) with `set -e -U` when they contain quotes.
  `[repo; 144]`
- The control-center exposes Tide: `tide_configure` checks
  `fish -c 'functions -q tide'`, then runs
  `fish -c 'tide configure'` in a terminal (`run_terminal`, i.e.
  `kitty --class dotfiles-control-center -e bash -lc ...`). `[repo]`

## Repo usage: modules/fish

- Files (all stow-linked into `~/.config/fish`): `config.fish`,
  `conf.d/0-tide.fish`, `conf.d/rustup.fish`, `fish_plugins`;
  `module.conf` sets `PACKAGES=(fish fisher)`. `[repo]`
- `config.fish` layout: an interactive block (greeting off,
  `zoxide init fish | source`, aliases, `ex`, `fc`), then
  `fastfetch` when interactive **and** `WAYLAND_DISPLAY` is set
  (terminal autostart), then the autologin gate, then `fish_add_path`
  lines. Machine-specific paths belong in conf.d or a local file, not
  here (file header comment). `[repo]`
- Autologin gate (outside the interactive block, so it runs on every
  fish start): `if uwsm check may-start; and string match -q
  '/dev/tty1' (tty)` → `clear` → `exec uwsm start
  hyprland-uwsm.desktop > /dev/null 2>&1`. The `uwsm check` guard
  matters because checking `WAYLAND_DISPLAY` alone missed an existing
  session on another VT. See `uwsm.md` for the uwsm side. `[repo;
  uwsm.md]`
- Login shell: the installer makes fish the login shell
  (`lib/system.sh set_login_shell_fish`, `chsh -s`, applied without a
  prompt because the getty autologin drop-in needs it to reach the
  tty1 block); `docs/system.md` documents the autologin flow.
  `[repo]`
- `tests/fish-autologin.sh` covers the gate: stub `uwsm` (logs calls,
  `check may-start` exit code overridable) and `tty` on `PATH`,
  `XDG_CONFIG_HOME` pointed at a copy of config.fish, runs
  `fish -c 'true'` (config.fish runs even non-interactively) and
  asserts: tty1 + may-start → `uwsm start hyprland-uwsm.desktop`;
  may-start fails → nothing starts and tty is never consulted;
  non-tty1 → nothing starts. Skips green when fish is missing.
  `[repo]`
- `conf.d/rustup.fish`: sources `$HOME/.cargo/env.fish` only when
  rustup created it (rustup is optional, no longer in the default
  package set). It shadows the system `vendor_conf.d/rustup.fish` by
  name (snippet dedup, see above), which instead appended
  `/usr/lib/rustup/bin` on login. `[repo; empirical]`
- Invocation patterns across the repo: fish is the **login shell**
  (getty autologin, interactive terminals); repo scripts are bash and
  run through `kitty --class dotfiles-control-center -e bash -lc
  '...'` (control-center, autostart) — not through fish. fish is
  invoked directly only for fish-specific work: `fish -c 'fisher
  update'` (installer), `fish -c 'functions -q tide'` +
  `fish -c 'tide configure'` (control-center), `fish --version`
  (control-center display). `[repo; grep 2026-12-17]`

## Disagreements

- None found between the installed 4.9.3-1 docs/man and the wiki or
  upstream: the startup order, abbr persistence change (3.6.0) and
  fisher behavior all match the shipped implementation. The only
  unverifiable-here fact is the position of `/etc/fish/conf.d`
  (step 2 above), taken from the shipped docs because `/etc` is
  read-only in the sandbox. `[144]`
