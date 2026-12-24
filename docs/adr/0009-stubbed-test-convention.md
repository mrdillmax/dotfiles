# Tests stub system tools on PATH and assert against invocation logs

Every test builds a throwaway `$HOME`/XDG tree and replaces system tools with
stub executables in `$work/bin` prepended to `PATH`; the stub logs invocations
and answers in the real tool's format, and assertions run against the log.
This keeps the suite deterministic and sandbox-safe — no live compositor, no
pacman — and the test must prove the stub fired, because a stub that never ran
makes checks pass vacuously. The one exception is a mechanism inside an
installed plugin, probed live with a guard skip.

## Evidence

- `tests/AGENTS.md`, "Conventions": the throwaway tree, stub logging, the
  real-format rule, the prove-the-stub-fired rule, the live-probe exception.
- `tests/hypr-float.sh`: the hyprctl stub answering `getoption` in the real
  two-line format.
- git: `e13769e` "docs: reorganize agent guidance into per-area AGENTS.md
  files".
