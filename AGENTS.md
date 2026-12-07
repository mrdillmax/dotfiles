# AGENTS.md — dotfiles repository

Personal Arch Linux + Hyprland dotfiles. The repo is the source of truth; the
installer links and renders files into `$HOME`.

- Module or package work (`modules/`, `packages/catalog.tsv`): follow
  `modules/AGENTS.md`.
- Moving or writing task files in `personal/`: follow
  `docs/task-files.md` first.

## Language

Write everything in English: code, comments, commits, plans, task files.
Chat with the user in Ukrainian when the user writes Ukrainian.

## Narration

One short line per action while working: `read bar.css`, `make test`,
`commit`. The durable history is the task's `notes:` and the commit.

## Focus

One task at a time, and each thought stays small: one question, one
decision, a few sentences of reasoning — not a long analysis of everything
around it. A question that grows beyond the task becomes a new task in
`personal/todo/`.

Decide once. When working on a task file, write the decision to its
`notes:` and act on it; for the rest of the run, read it back instead of
re-deriving it.

Issue only the immediate next tool call (or one small batch). Do not plan
later batches or draft file contents before seeing the tool output.

After each subtask or decision, post a one-line chat summary: what you
decided and what's next. The detail lives in the task file (Persistence
rule).

## Sandbox

The agent runs inside a bubblejail sandbox (`ai-box`): the project directory
is the only writable tree. `/` is read-only, `$HOME` and `/tmp` start empty,
and live services, rendered configs and other disks are out of reach. The
layout is fixed and cannot be widened from inside; when a task needs a live
path, ask the user to bind it read-only.

`AI_BOX=1` marks the sandbox: `scripts/audit.sh` downgrades the checks that
fail only because the sandbox hides the live `$HOME`. The variable is set
outside the repository, when the agent starts.

## Hard rules (never break)

1. **Never** run `sudo`.
2. **Never** run `install.sh` without `--dry-run`. `--dry-run` must change
   nothing and must never call `sudo`.
3. **Never** run `git push`. English commits are allowed.
4. **Never** write to live files (`~/.config`, `~/.local`, `/etc`). They
   change only through `install.sh`, run by the user. System files (`/etc`):
   only `install.sh --system`, one file at a time, with a diff and the user's
   confirmation.
5. **Never** commit secrets or generated output. The pre-commit hook enforces
   this; never bypass it.
   - Secrets: `personal/`, `pihole.toml`, `.env`, `*.secret`, `*.token`,
     `*.pem`, `*.key`, `*.kdbx`, `*.ovpn`, `id_*` (SSH).
   - Generated: matugen colors and rendered configs. Only templates are
     committed.
   - Hardcoded `/home/<user>` paths, disk UUIDs.
6. **Never** fake or weaken tests. If a test fails, investigate the cause or
   ask the user.

## Allowed without asking

- Reading and editing files inside the repo.
- `./install.sh --dry-run`, `./install.sh --doctor`
- `make test`, `make lint`, `make check`, `./tests/run.sh`
- `git status`, `git diff`, `git add`, `git commit` (repo files only).

## Repository notes

Read the tree for the rest. Non-obvious parts:

- `modules/<name>/`: one module per feature; `home/...` maps to `$HOME`.
- `hosts/<host>/` and `profiles/gpu/`: per-machine and per-GPU overrides.
- `packages/catalog.tsv`: package catalog; keep the column order.
- `migrations/`: numbered scripts, run when the repo version advances.
- `system/`: opt-in `/etc` files, installed only with `--system`.
- `THIRD_PARTY.md`: records vendored third-party code; add an entry when
  vendoring new files.
- `personal/`: git-ignored task files, one per task under
  `personal/<status>/NNN-slug.md` (see `docs/task-files.md`).

## Testing

- After every change run `make lint` and the test for the area
  (`./tests/run.sh`).
- A new test gets a mutation check: break the target once, confirm the test
  fails, then restore it.
- Before a commit that touches several areas, run `make check`.
- `make check` also runs `audit` and `doctor`, which inspect the live
  machine; in the sandbox they see only part of it. Their findings describe
  the environment, not the repo.
- Tests use a temporary HOME and stub system tools; they never touch live
  files.

## Information sources

Before using `websearch` or `webfetch`, try local sources first:
- `man <command>` or `<command> --help` for CLI tools
- `README.md`, `docs/`, or module files in the repo

Use `websearch` only when local sources don't exist or don't cover the question.

## External config options

When adding any config option for an external tool (Hyprland, systemd,
playerctl, dunst, etc.), verify it exists before writing it.

- For Hyprland: `hyprctl getoption <name>` or the wiki.
- For systemd: `systemctl show -p <property> <unit>` or `man <unit>.service`.
- For other tools: `--help`, `man`, or source code.

Do not guess option names. A wrong option silently breaks the feature
at runtime — the test suite cannot catch it.

Removing or renaming an option takes the same evidence: grep the old
name so no reference survives, and verify the new one exists.

## Task workflow

If there is no task file in `personal/doing/`, skip Task workflow, the
Persistence rule and code-review: execute the user's request directly.

Every task is done by a fresh agent that remembers nothing. The user runs
`/clear` after each task. All state lives in `personal/`:
`todo/` -> `doing/` -> `unverified/` -> `done/`.

Reading rule: read the current task file at the start. For `unverified/`
and `done/`, use `grep -n` or `tail` instead of reading whole files
(token cost). Stay inside the current subtask: read the file it touches
(whole when you will edit it, grep when only locating), and skip adjacent
or unrelated files.

Persistence rule: a long run gets compacted; files survive it. The moment you
learn something a later step needs — a fact, a decision, a dead end, a file
that turned out to be irrelevant — append one short line to the task's
`notes:` meta key. Keep drafts, harnesses and snippets in
`personal/` as well: `/tmp` is wiped and cannot be recovered. Record the
test baseline before editing: a green suite that turns red is your
change; a failure already noted is not.

Commands from the user (Ukrainian):

- **"наступна задача"** (or a named task): run the workflow below.
- **"перевірено: <name>"**: move that task to `done/` with
  `scripts/task-move.sh` (see `docs/task-files.md`).
- **"додай задачу: <text>"**: create a task file in `personal/todo/`. If the
  text is vague, rewrite it as one concrete goal, show it, then add it.

Triage rule. A pasted error is a symptom, not a diagnosis: reproduce it
and find the failing mechanism before changing code. Fix the mechanism,
not the line the message names.

Workflow for one task. Do not stop between steps, except for interview
questions, plan approval and real blockers. A task that waits for the user
or an external fact goes to `blocked/`:
`scripts/task-move.sh blocked --title <t> --notes <what it waits for>`.
Do not start the next task.

1. Take the named task, otherwise the first file in `personal/todo/`. Move
   it to `doing/`: `scripts/task-move.sh doing --title <t>`.
2. **Interview first** (see Agent skills). Look in the repo before asking and
   read the relevant existing files (Control Center, `hyprland.lua`, waybar
   config, ...). Ask only what the repo cannot answer; say what you checked and
   what you still need. If the description has no concrete symptom or expected
   outcome, or uses vague words ("opens a terminal", "slow", "broken"), ask
   for the exact observable behavior. Write the answers into the task's
   `notes:`.
3. **Plan**: write the plan as subtasks in the task file (one file or one
   behavior each). Do not create plan or design files in the repo. Until the
   grilling frontier is empty and the user confirms the design, edit nothing
   except the task's `notes:`.
4. Implement all subtasks in the existing style (see Style). Smallest
   change that completes the task: reuse an existing helper or module
   first, then a standard tool, and write new code last. Touch only what
   the task needs. Do not delete pre-existing dead code or comments;
   mention them. Remove only what your change made unused. If something
   is unclear, ask; do not guess.
5. Run `make lint` and the matching test (`make check` if several areas
   changed).
6. Review the diff with `code-review`, fix the findings, then commit
   (English message, no push).
7. Move the task to `unverified/` (format: `docs/task-files.md`):
   `scripts/task-move.sh unverified --title <t> --commit <hash> --files <paths> --check <text>`.
8. Stop. Report in Ukrainian: changed files, checks run, what the user must
   verify after `./install.sh`. You cannot verify live behavior: say exactly
   what you checked and what you did not.

## Autonomous mode

The prompt starts with "Autonomous mode" and hands you one task file that
is already in `doing/`: work on that task only; never start another one.
The task file counts as the approved design: never wait for confirmation —
the interview and plan-approval pauses of Task workflow do not apply. Run
Task workflow steps 4-8 unchanged.

Blocked flow. If the task cannot continue without information only the
user has (a question the repo cannot answer), block the task instead of
asking in chat:

1. Write the concrete questions into the task file under a `Questions:`
   section.
2. Move the task: `scripts/task-move.sh blocked --title <t> --notes <what
   it waits for>`.
3. Repeat the same questions in the chat reply, in Ukrainian.
4. Stop.

Before you stop, handle uncommitted work: stash it, or record what is
uncommitted in the task's `notes:`.

## Agent skills

- Interview (every task): `grilling`.
- Coding discipline: `karpathy-guidelines`.
- Bug fix or new module: `tdd`. A failure you cannot explain:
  `diagnosing-bugs`.
- UI / visual / UX (waybar CSS, rofi, hyprlock, control-center, menus):
  `ui-ux-pro-max`. It advises; the existing style wins.
- Before commit: `code-review` on the task's diff. For its Spec axis, the
  spec is the task file in `personal/doing/`. Its review subagents are the only
  subagents allowed, and they are read-only. Never start any other subagent.
- Editing this file or any doc an agent reaches by a pointer:
  `writing-for-agents`.
- Docs / README text: `technical-documentation`, then `stop-slop`.

### Issue tracker

Tasks tracked locally in `personal/` (see `docs/task-files.md`). See `docs/agents/issue-tracker.md`.

### Domain docs

Single-context layout: `GLOSSARY.md` at the root, ADRs in `docs/adr/`. See `docs/agents/domain.md`.

## Style

Stay in the style that already exists, visual and code:

- Visual: theme, matugen templates, colors, fonts, icons, sizes, spacing,
  layout of menus and pages.
- Code: shell style, naming, file layout, and how existing modules solve the
  same problem.

Before writing, look at a similar existing module or script and follow it.
Any deviation only with the user's confirmation.
