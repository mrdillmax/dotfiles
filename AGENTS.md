Personal Arch Linux + Hyprland dotfiles; the installer links and renders
repo files into `$HOME`.

- Modules or packages (`modules/`, `packages/catalog.tsv`): read
  `modules/AGENTS.md`.
- Task files (`personal/`): read `docs/agents/task-files.md` first (or
  `docs/agents/issue-tracker.md` when a skill mentions tickets or an issue
  tracker).
- Domain vocabulary or ADRs (`GLOSSARY.md`, `docs/adr/`): read
  `docs/agents/domain.md`.
- Agent instructions or harness (writing `AGENTS.md` files, skills,
  hooks, tooling): read `docs/agents/harness.md`.
- Tests (`tests/`): read `tests/AGENTS.md`.
- Migrations (`migrations/`): read `migrations/AGENTS.md`.
- Repo docs (`docs/`): read `docs/AGENTS.md`.

## Language

Write code, comments, commits, plans, and task files in English. Reply to
the user in Ukrainian when the user writes Ukrainian, and write task final
reports and blocked questions in Ukrainian.

## Focus

Work one task at a time; keep each thought to one question, one decision,
and the immediate next tool call (or small batch). Wait for tool output
before planning later steps or drafting file contents.

Decide once: when working on a task file, append decisions to its `notes:`
and read them back instead of re-deriving them. Split side questions that
outgrow the task into `personal/todo/`.

Before starting a subtask (not per individual command), output one brief
Ukrainian line (5–8 words) in the same turn as your tool call saying what
you are doing, and keep going. Speak longer only for interview/plan
pauses, blockers, or the final report.

## Sandbox

Inside `ai-box`, only the repo tree is writable (`/`, live `$HOME`,
services, and other disks are out of reach, and `/tmp` starts empty).
What works for testing rendered configs in a temp `$HOME`:
`Hyprland --verify-config` (no GPU needed) and the stubbed test suite.
Headless compositors abort here (no `/dev/dri`), and GTK apps (waybar,
rofi) have no headless render path — `AQ_BACKENDS` is Qt-only. Never
touch the live Wayland session: no probe windows, no screen captures.
Visual checks defer to the user's live `./install.sh` verification (the
`unverified/` → `done/` step of the task workflow). Ask the user to
bind-mount a live path read-only only when a task needs real machine
state.

## Hard rules

1. Run `install.sh` only with `--dry-run`, or `--system` one `/etc` file
   at a time after showing a diff and getting user confirmation.
2. Never run `git push`.
3. Commit templates and `$HOME`-relative paths only — keep generated output
   (matugen colors, rendered configs), `/home/<user>` paths, and disk UUIDs
   out of commits.
4. Keep tests genuine: investigate failures rather than weakening or
   faking checks.

## Repo conventions

Unwritten mappings not obvious from the tree:

- `modules/<name>/home/...` maps to `$HOME`.
- `packages/catalog.tsv`: keep the column order.
- `THIRD_PARTY.md`: add an entry when vendoring third-party code.
- `personal/<status>/NNN-slug.md`: git-ignored tasks (`todo/`, `doing/`,
  `unverified/`, `done/`, `blocked/`).

## Testing

- Every change: run `make lint` and the matching test (`./tests/run.sh`).
- Multi-area changes before commit: run `make check`. Under `AI_BOX=1`,
  `audit`/`doctor` warnings about missing live `$HOME` describe the
  sandbox, not the repo.
- Test conventions, stub rules and gotchas: `tests/AGENTS.md`.

## External options and docs

Verify external tool options (Hyprland, systemd, playerctl, dunst, etc.)
before writing them: grep the repo for existing usage of the same tool
first — repo scripts match the installed versions, while `man` pages and
wikis can lag — then `--help`, `man`, or `websearch`; tests cannot catch
wrong names. Existing usage and stubs share assumptions: when code
parses a tool's output, verify the format against the tool itself — its
source, docs or a real invocation; a repo parser is evidence of intent,
not of format. Confirm
any claim you write into a comment (kernel behavior, tool semantics)
against a source you actually read — man page, source code, official
docs; treat search snippets as leads. When removing or renaming an
option, grep the old name so no reference survives.

## Task workflow

If there is no task file in `personal/doing/` and no task command below,
skip Task workflow, the Persistence rule, and `code-review`: execute the
user's request directly.

Each task runs in a fresh session (`/clear` between tasks); all state
lives in `personal/`.

- **Reading rule**: read the active task file; inspect `unverified/` and
  `done/` with `grep -n` or `tail`. Inside a subtask, read edited files
  whole, use `grep` only to locate targets, and skip unrelated files.
- **Persistence rule**: append decisions, facts, dead ends, and test
  baseline (green vs pre-existing failures) to the task's `notes:` as you
  go, and store drafts in `personal/` instead of `/tmp`.
- **Triage rule**: treat a pasted error as a symptom, not a diagnosis —
  reproduce it and find the failing mechanism before editing code.

User commands (Ukrainian):

- **"наступна задача"** (or a named task): run steps 1–8 below.
- **"перевірено: <name>"**: move the task to `done/` with
  `scripts/task-move.sh`.
- **"додай задачу: <text>"**: rewrite vague text into one concrete goal,
  show it, and add it to `personal/todo/`. The task text steers an agent,
  not a human: phrase it with `docs/agents/harness.md` and
  `writing-for-agents`. Split repo-wide or multi-area work
  (>1 session / ~3–5 files) into ordered task files in `personal/todo/`
  with dependencies in `notes:`.

Run steps 1–8 without stopping except for interview questions, plan
approval, and real blockers (block waiting tasks via
`scripts/task-move.sh blocked --title <t> --notes <what it waits for>`,
and never start a second task):

1. Take the named task or the first file in `personal/todo/`; move it to
   `doing/` with `scripts/task-move.sh doing --title <t>`.
2. **Interview** (`grilling`): read relevant repo files first, then ask
   only what the repo cannot answer (observable behavior over vague words);
   record answers in `notes:`.
3. **Plan**: write subtasks in the task file (one file or behavior each).
   If scope outgrows one session, move remaining parts into new task files
   in `personal/todo/` and keep only the first focused slice here. Wait
   for design confirmation before editing anything except `notes:`, and
   create no separate plan/design files in the repo.
4. Implement subtasks in the existing style using the smallest change
   (existing helper first, standard tool second, new code last). Leave
   pre-existing dead code untouched and mention it; remove only what your
   change made unused; ask when unclear. Fixes you discover but the task
   did not ask for go into the task's `notes:` (or a new todo file): the
   diff ships what the task asked for.
5. Run `make lint` and matching tests (`make check` across multiple areas).
6. Run `code-review` on the diff, fix findings, and commit in English.
7. Move to `unverified/` (`docs/agents/task-files.md`):
   `scripts/task-move.sh unverified --title <t> --commit <hash> --files <paths> --check <text>`.
8. Stop and report in Ukrainian: changed files, checks run, and what the
   user must verify live after `./install.sh`.

## Autonomous mode

When prompted with `Autonomous mode` for a task already in `doing/`, work
only on that task, treat it as approved design, and run steps 4–8.

If blocked on user-only information, block the task instead of waiting in chat:
1. Write concrete questions in the task body (above any --- meta block) under ## Questions.
2. Run `scripts/task-move.sh blocked --title <t> --notes <what it waits for>`.
3. Repeat the questions in Ukrainian in chat and stop (stash uncommitted
   work or note it in `notes:`).

## Agent skills

- Interview: `grilling`.
- Coding discipline: `karpathy-guidelines`.
- Bug fix or new module: `tdd`; unexplained failure: `diagnosing-bugs`.
- UI / visual / UX (waybar, rofi, hyprlock, control-center, menus):
  `ui-ux-pro-max` (existing style wins).
- Pre-commit review: `code-review` (Spec = task file in `personal/doing/`;
  its read-only review subagents are the only subagents allowed).
- Editing `AGENTS.md` or pointer docs: `writing-for-agents`.
- Docs / README text: `technical-documentation`, then `stop-slop`.

## Style

Match the existing visual style (theme, matugen templates, colors, fonts,
icons, spacing, layout) and code style (shell conventions, naming, file
layout). Read a similar existing module or script before writing; ask
before deviating.
