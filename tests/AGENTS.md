# Shell test suite

Run everything with `./tests/run.sh` (or `make test`); pass file patterns to
run a subset: `./tests/run.sh hypr-float`. Each file runs standalone:
`bash tests/<name>.sh`.

## Conventions

- Every test builds a temporary `$HOME`/XDG tree (`mktemp -d`, cleaned by an
  EXIT trap) and stubs system tools: write stub executables into
  `$work/bin`, prepend it to `PATH`, log their invocations to a file, and
  assert against the log. See `tests/hypr-float.sh` for the full pattern.
- Stubs answer in the format the real tool emits, not the format the
  script under test assumes — take it from the tool's source or docs, not
  from existing stubs. Hyprland 0.57 `hyprctl getoption` answers two lines
  (`int: N` plus `set: ...`).
- Scripts under test expose state via an overridable directory (e.g.
  `STATE_DIR`, as used by nightlight and hypr-float); point it at a temp
  dir instead of touching the live `$HOME`.
- Never touch the live Wayland session or real configs; headless
  compositors and GTK apps have no render path in the sandbox (see
  `AGENTS.md`, Sandbox section).
- New tests must include a mutation check: break the target behavior,
  confirm the test goes red, restore, confirm green.

## Gotchas

- `grep -q` inside a pipeline fails with exit 141 (SIGPIPE) under
  `set -o pipefail`. Capture the output into a variable first, then grep
  the variable.
- `env -i PATH=...` strips bash from `PATH`, so the shebang itself fails
  (`env: 'bash': No such file or directory`). To test a "command missing"
  guard, build a directory containing only a symlink to bash.
- `git checkout -- <file>` restores the staged version, not your last
  edit. After a mutation check, re-verify the file (diff and trailing
  newline — `tests/style.sh` checks the latter) instead of trusting the
  index.
