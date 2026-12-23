# Shell test suite

Run everything with `./tests/run.sh` (or `make test`); pass file patterns to
run a subset: `./tests/run.sh hypr-float`. Each file runs standalone:
`bash tests/<name>.sh`.

## Conventions

- Every test builds a temporary `$HOME`/XDG tree (`mktemp -d`, cleaned by an
  EXIT trap) and stubs system tools: write stub executables into
  `$work/bin`, prepend it to `PATH`, log their invocations to a file, and
  assert against the log. See `tests/hypr-float.sh` for the full pattern
  (`tests/audit-units.sh` runs `scripts/audit.sh` this way).
- Live-probe exception: a mechanism that lives in installed plugins cannot be
  stubbed — `tests/qt-theme.sh` launches the real Qt stack offscreen with a
  guard skip; it pins both `HOME` and `XDG_CONFIG_HOME` (HOME alone does not
  redirect the Qt config read).
- `tests/run.sh` exports `HOME` and the XDG config/state/data/cache dirs into
  a throwaway tree for the whole run, so a test that forgets its own pin leaks
  into that tree, not the live `$HOME`. Standalone runs (`bash tests/<name>.sh`)
  carry no such backstop.
- Prove the stub fired: after a stub-driven check, assert the stub
  consumed its answers (queue file empty) or its menu header is in the
  captured output — a stub that never ran makes the check pass
  vacuously (task 133: an array queue the `choose()` stub never read).
- To test a function of a module's bin script, source the script; the
  script guards its dispatcher with `if [[ ${BASH_SOURCE[0]} == "$0" ]]`
  (pattern: `tests/battery.sh` + `battery-alert.sh`) — add the guard when
  the script lacks it.
- Stubs answer in the format the real tool emits, not the format the
  script under test assumes — take it from the tool's source or docs, not
  from existing stubs. Hyprland 0.57 `hyprctl getoption` answers two lines
  (`int: N` plus `set: ...`).
- Scripts under test expose state via an overridable directory (e.g.
  `STATE_DIR`, as used by nightlight and hypr-float); point it at a temp
  dir instead of touching the live `$HOME`.
- Point XDG dirs at the temp tree; copy a repo file into it when the test
  needs the real one, so write paths in the script under test cannot dirty
  the repo.
- Never touch the live Wayland session or real configs; a test that needs a
  compositor starts a private one, never the host's.
- Fixture home paths use a synthetic username (`/home/testuser/...`), never
  the live one: root AGENTS.md hard rule 3 keeps user-home paths out of
  commits, and the scanners skip `tests/` without waiving that rule.
- Guard optional interpreters with `command -v`: record a pass and skip
  when missing.
- Installer dry-run smoke: `tests/install-dry-run.sh` runs the real
  `install.sh --dry-run` headless (env -i; stubs `Hyprland --version-json`,
  `hyprctl monitors -j`, `pacman -Qq`, `getent`); reuse its fixture instead
  of hand-rolling stubs.
- Render behavior checks (prove a render-path change is behavior-neutral):
  source `lib/common.sh` + `lib/install.sh` in a `set -u` subshell, export
  every global `render_template` substitutes (list: `tests/stow-link.sh`),
  stub `firefox_profile_dir` for `@FIREFOX_PROFILE_DIR@` templates, and
  `cmp` the old-lib (`git show HEAD:lib/install.sh`) vs. new-lib renders.
  Keep one `REAL_HOME` for both runs: `@HOME@` lands in the rendered text.

## Mutation checks

Every new test includes one: break the target behavior, confirm the test
goes red, restore, confirm green, and record the red/green result in the
task's `notes:` so the pre-commit review can verify it.

- Delegate it to one Check subagent. Brief: the test file, the mutation,
  the expected `FAIL` line. The report: red/green, the `FAIL` line, and a
  clean diff after restore. The main agent records it in `notes:`.
- Confirm by running the specific test file (`./tests/<name>.sh`) and
  grepping its `FAIL` line, instead of scanning full-suite output.
- Keep a copy of the file before mutating it and restore from that copy:
  `git checkout -- <file>` restores the staged version, not your last
  edit. After restoring, re-verify the file (diff and trailing newline —
  `tests/style.sh` checks the latter).
- When the check is "keeps the first value", vary the stub's answer across
  calls: an identical answer cannot fail it.
- A mutation must stay syntactically valid: run `bash -n` on the mutated
  file before the test run. A red from a parse error proves nothing about
  behavior — re-mutate so only the target behavior changes.
- When the same helper exists as copies in several scripts (a keep-copies
  dedup decision, e.g. tasks 127-129), each copy needs its own mutation:
  mutate one copy and confirm the test covering that copy goes red. A green
  test for one copy says nothing about the others.
- A `sed` substitution or range extraction that matches nothing exits 0 and
  changes nothing: an empty file passes `perl -c` and runs rc=0, and `[@]`
  in a pattern is a bracket expression that misses `${arr[@]}`. Verify the
  artifact changed (diff or size) before drawing conclusions.
- Mutating a multi-line block: prefer `perl -0pi -e` over a `sed` range
  deletion (the range dies on escaping), but a block replacement can still
  leave an empty guard (`if [[ ... ]]; then` with no body before `fi`),
  which bash rejects as a syntax error — the run then fails for the wrong
  reason.

## Compositor and GUI tests

Inside ai-box only the repo tree is writable and `/dev/dri` is not granted;
ai-box is a host script outside the repo, so every device grant below is the
user's call. The repo ships each harness plus its skip path.

- `tests/hypr-headless.sh` runs the real Hyprland config on a render node
  instead of stubs, with software rendering (`LIBGL_ALWAYS_SOFTWARE=1`), a
  private `XDG_RUNTIME_DIR`, `AQ_NO_KMS_REQUIREMENT=1`, and `env -i`. It
  skips green when no render node exists, and when the node's driver is
  `nvidia`: the proprietary driver has no software-rendering path for a
  second private compositor (`CBackend::create()` fails with and without
  `LIBGL_ALWAYS_SOFTWARE`), see task 162. Activating it in ai-box needs a
  read-write bind-mount of a render-only node (e.g. `/dev/dri/renderD128`).
- `tests/gamescope-render.sh` is the stubs-free GUI-client test: gamescope's
  headless backend needs no render node and no GPU (`vulkan-swrast` supplies
  the CPU Vulkan device), so it runs wherever gamescope and `vulkan-swrast`
  are installed and skips green otherwise.
  - Inside ai-box it needs `--dev-bind /dev/udmabuf /dev/udmabuf`: lavapipe
    exposes `VK_EXT_image_drm_format_modifier` only with dma-buf support, and
    gamescope aborts on its cursor texture without it.
  - It starts gamescope on a private `XDG_RUNTIME_DIR` with `-R` pointing at
    a pre-created file, stages the repo rofi and waybar configs with palette
    stubs (the matugen output is not in the repo), and pins
    `__EGL_VENDOR_LIBRARY_FILENAMES` to the mesa vendor, or Xwayland crashes
    through libEGL_nvidia and takes gamescope down on SIGTERM.
  - waybar is attempted: gamescope 3.17 advertises no
    `zxdg_output_manager_v1`, which waybar 0.16 requires. The known gap is
    recorded; any other exit fails.
- Other headless compositors abort in ai-box (no `/dev/dri`), and
  `AQ_BACKENDS` is Qt-only.

## Gotchas

- A stub that reads stdin (`cat >>log`) blocks forever when the command under
  test is invoked from an interactive session without a stdin redirect (the
  stub then waits on the terminal; a non-interactive runner hides this via
  EOF). Guard the drain: `[ -t 0 ] || cat >>log`. Reproduce with an idle TTY:
  `mkfifo in; sleep 900 >in & script -qec 'bash tests/<name>.sh' /dev/null <in`.
- A stub of a picker wrapper echoes the full selected row, markers included
  (`6 (current)`), as the real wrapper does: the caller parses the marker off,
  so a bare-value stub leaves that strip branch untested (task 113: review
  caught it, the suite did not).
- The `pick_icon` stub in `tests/control-center.sh` captures raw `"$@"`: the
  prompt line first, then `icon|label` spec rows. Match a captured label after
  the pipe (`'\|(Enable|Disable) idle'`): a `^` anchor never matches an
  icon-prefixed row, so a negative check written with one passes vacuously
  (task 181: two absence checks stayed green until the anchor was fixed).
- `grep -q` inside a pipeline fails with exit 141 (SIGPIPE) under
  `set -o pipefail`. Capture the output into a variable first, then grep
  the variable.
- A redirect inside `$(<file 2>/dev/null)` silently yields an empty
  string even when the file exists: bash reads the file directly only
  for the exact `$(<file)` form. Use `$(cat file 2>/dev/null)` when a
  redirect is needed; `tests/style.sh` bans the pattern.
- `grep -r --exclude-dir=docs` matches the basename at any depth, so it also
  skips a shipped `modules/<name>/.../docs/` subtree: exclude a top-level
  directory by full path (`grep -v "^$ROOT/docs/"`) instead.
- `env -i PATH=...` strips bash from `PATH`, so the shebang itself fails
  (`env: 'bash': No such file or directory`). To test a "command missing"
  guard, build a directory containing only a symlink to bash.
- "Command missing" assertions need an explicit `PATH`: the host's
  `~/.local/bin` is on the default PATH and provides this repo's own
  module scripts, so an inherited `$PATH` can mask the dead reference
  and keep the test green. Use an explicit `PATH` (see `tests/firewall.sh`
  and `tests/hypr-float.sh`).
- An associative-array subscript with spaces: a literal
  `${arr[Odd "Quote" Mouse]}` loses its quotes at expansion and looks
  up the wrong key (a false fail). Quote the subscript or pass the key
  through a variable: `${arr[$key]}`.
- The write tool drops a new file's final newline. `tests/style.sh` checks
  every text file, tracked and untracked, so the suite catches it — still
  confirm the last byte after writing a new file: `tail -c1 <file> | od -c`.
- `install.sh` resets `DRY_RUN`, `ASSUME_YES` and `VERBOSE` to 0 when it is
  sourced, so an environment override is silently lost. Set them after the
  `source` line (the `ASSUME_YES_AFTER` pattern in `tests/system-files.sh`).

### shellcheck

`shellcheck -x tests/<name>.sh` is faster than the full `make lint` while
iterating on one test file.

- Above `source "$var"`, add `# shellcheck source=/dev/null`; if a
  similarly named local triggers SC2153, disable it on that line.
- A stub's single quotes keep its `$vars` for run-time expansion, so SC2016
  fires on the writer: disable it above the `printf` with the reason (see
  `tests/doctor-managed.sh`).
- SC2034 flags state variables only a sourced script reads. Build them as one
  `export` line (the `tests/services.sh` pattern); arrays cannot be exported,
  so give each `declare` its own `# shellcheck disable=SC2034 # reason`.
- SC2319 fires on a `$?` that appears a second time inside the same condition
  chain (`[ $? -gt 0 ] && exit $?`: the second `$?` reads the `[` test, not
  the command, so the exit is always 0). Capture the status once right after
  the command (`rc=$?`) and test `$rc` — the `expect $?` pattern in
  `tests/diag-output.sh` passes it as an argument instead.
