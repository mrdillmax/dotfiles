Personal Arch Linux + Hyprland dotfiles; the installer links and renders
repo files into `$HOME`.

- Modules or packages (`modules/`, `packages/catalog.tsv`): read
  `modules/AGENTS.md`.
- Task files (`.tasks/`): read `docs/agents/task-files.md` first (or
  `docs/agents/issue-tracker.md` when a skill mentions tickets or an issue
  tracker).
- Domain vocabulary or ADRs (`GLOSSARY.md`, `docs/adr/`): read
  `docs/agents/domain.md`.
- Agent instructions or harness (writing `AGENTS.md` files, skills,
  hooks, tooling, subagent judgment): read `docs/agents/harness.md`.
- Tests (`tests/`, mutation checks, stubs, compositor tests): read
  `tests/AGENTS.md`.
- Migrations (`migrations/`): read `migrations/AGENTS.md`.
- Repo docs (`docs/`): read `docs/AGENTS.md`.

## Language

Write code, comments, commits, plans, and task files in English. Reply to
the user in Ukrainian when the user writes Ukrainian, and write task final
reports and blocked questions in Ukrainian. Subagent briefs and reports
stay in English.

## Focus

Work one task at a time; keep each thought to one question, one decision,
and the immediate next tool call (or small batch). Wait for tool output
before planning later steps or drafting file contents.

Before starting a subtask (not per individual command), output one brief
Ukrainian line (5–8 words) in the same turn as your tool call saying what
you are doing, and keep going. Speak longer only for interview/plan
pauses, blockers, or the final report.

## Subagents

The main agent (you, the agent holding the task; not the human user)
keeps decisions, the task file, and commits. A subagent
starts with a clean context, does one bounded job, and returns a short
report, so raw output stays out of the main agent's window. Delegate by default:

- **Find**: where a symbol, option, or pattern is used; which files a
  change touches; a repo-wide sweep.
- **Verify**: a tool option, output format, or comment claim against the
  man page, source, docs, or `docs/agents/tool-docs/`.
- **Digest**: a large file, log, or lint/test run; the report carries the
  failing lines and the cause.
- **Fix**: an isolated change with a one-file or one-behavior spec; the
  main agent reads the diff.
- **Check**: mutation checks, `code-review`.

Stay inline for one grep or one file read. Delegate once the job needs
more than three tool calls or its raw output would pass ~50 lines.

Brief the subagent with: the question or spec, the paths in scope, and
the return format (default: one
`path:line` plus a one-line finding per hit, at most 20 lines). A brief is
read-only unless it names the files the subagent may edit.

One agent works at a time: the main agent or a single subagent. Launch one
subagent, then end your turn and make no tool calls or edits until its
report arrives (results arrive automatically); the next subagent starts
only after you read that report. Independent jobs run one after another —
the exception is the code-review skill's read-only Standards/Spec axes,
which run in parallel per that skill.

Open the cited `path:line` before building on a report. Only the main agent
runs `scripts/task-move.sh`, appends `notes:`, and commits; record a
report's finding in `notes:` when a later step needs it.

## Consulting an external model

The user has a stronger chat model in the browser; you have no direct
access to it, they relay both ways. Whenever a task needs a plan or a
choice between designs — even a modest one — draft a consultation brief
and post it in chat as one copyable block before deciding. The brief
carries what the model cannot know: the task in one or two sentences,
the relevant constraints and repo facts, the options considered, and the
exact decision to make. Its answer (and its follow-up questions, relayed
the same way) feeds the Task workflow plan step; record the decision in
the task `notes:`.

Decide inline instead for single-line edits, naming, and choices the
repo already answers — the brief is for real design choices, not for
doing the task. A brief that only repeats the user's request wastes the
round trip.

## Sandbox

Inside `ai-box`, only the repo tree is writable; live system paths (`/`,
`/etc`, `/boot`) are readable, but the live `$HOME` outside the repo is
masked in this environment; services and other disks are out of reach, and
`/tmp` starts empty. When diagnosis needs live user state (installed configs,
caches, user services), ask the user to paste the command output instead of
reading those paths. Test rendered
configs in a temp `$HOME` with `Hyprland --verify-config` (no GPU needed),
the stubbed suite, and the compositor/GUI tests described in
`tests/AGENTS.md`. Never touch the live Wayland session: no probe windows,
no screen captures.

Visual checks defer to the user's live `./install.sh` verification (the
`unverified/` → `done/` step of the task workflow). Ask the user to
bind-mount a live path read-only only when a task needs real machine
state.

## Hard rules

1. Run `install.sh` only with `--dry-run`. Apply `/etc` files through the
   `lib/` functions or scripts directly, one file at a time, after showing a
   diff and getting user confirmation.
2. Never run `git push`.
3. Commit templates and `$HOME`-relative paths only — keep generated output
   (matugen colors, rendered configs), `/home/<user>` paths, and disk UUIDs
   out of commits.
4. Keep tests genuine: investigate failures rather than weakening or
   faking checks.
5. `personal/` is git-ignored private data: never stage it. The agent docs
   (`AGENTS.md` files, `docs/agents/`) and the task files (`.tasks/`) are
   tracked and ship in a commit, so a citation inside them must resolve in
   a fresh clone — no path that only exists on this machine.

## Testing

- Every change: run `make lint` and the matching test
  (`./tests/run.sh <pattern>`).
- Empty-diff audit tasks: `make lint` still runs; the full suite is
  optional as a baseline for `notes:`.
- UI changes get a visual self-check: run
  `scripts/ui-shot.sh <config-tree> -- <client>`, read the printed PNG
  before reporting and name in the report which client was seen. The
  repo's layer-shell stack (rofi, waybar, hyprlock, control-center
  menus) hits a documented gamescope gap — no frames without an
  xdg-toplevel window, plus waybar's missing zxdg_output_manager_v1:
  fall back to property-level checks and name the gap in the report
  (`docs/agents/tool-docs/gamescope.md`).
- Multi-area changes before commit: run `make check`. Under `AI_BOX=1`,
  `audit`/`doctor` warnings about missing live `$HOME` describe the
  sandbox, not the repo.
- Test conventions, mutation checks, stub rules, gotchas: `tests/AGENTS.md`.

## External options and docs

Verify an external tool's options (Hyprland, systemd, playerctl, dunst,
etc.) before writing them; tests cannot catch wrong names. Sources in
order:

1. `docs/agents/tool-docs/`: stamped, installed-version-verified
   references (Hyprland Lua API, dispatchers, window rules, hyprctl,
   gotchas, upstream bugs). Search `INDEX.md`; `INVENTORY.md` maps tool ->
   config location -> installed version.
2. Existing repo usage of the same tool (grep): repo scripts match the
   installed versions, while `man` pages and wikis can lag.
3. `--help`, `man`, then `websearch`.

Arch-level question about this setup (pacman semantics, AUR/yay,
bootloader/UEFI, GPU drivers, Hyprland prerequisites, audio stack, btrfs
snapshots, update policy): read `docs/agents/arch-wiki/INDEX.md` first —
one stamped summary per topic, verified against this repo; the numbered
list above answers tool-option questions.

When code parses a tool's output, verify the format against the tool
itself (its source, docs, or a real invocation): a repo parser or stub
shows intent, not format. Confirm any claim you write into a comment
(kernel behavior, tool semantics, repo history) against a source you read
(man page, source, official docs, git log/show); treat search snippets as
leads. When removing or renaming an option, grep the old name so no
reference survives.

## Task workflow

If there is no task file in `.tasks/doing/` and no task command below,
skip Task workflow, the Persistence rule, and `code-review`: execute the
user's request directly.

Each task runs in a fresh session (`/clear` between tasks); all state
lives in `.tasks/`.

- **Skill pipeline** (before step 1, for tasks that need design
  alignment): ask the user to invoke the user-only skills in order —
  `@grill-with-docs`, `@to-spec`, `@to-tickets`; the agent never invokes
  them itself (`disable-model-invocation: true`), so naming them and
  waiting is the mechanism. Where artifacts land: resolved terms into
  `GLOSSARY.md`, approved decisions (the spec's "why") into an ADR under
  `docs/adr/` (docs/agents/domain.md), tickets into `.tasks/todo/`
  (docs/agents/issue-tracker.md); the skills' own defaults (`.scratch/`,
  triage labels, gh) never apply — `ready-for-agent` rides as a body
  `Status:` line. Skip for one-line fixes.
- **Reading rule**: read the active task file; inspect `unverified/` and
  `done/` with `grep -n` or `tail`. Orient with excerpts; read whole
  only files you will edit. Inside a subtask, read edited files whole,
  use `grep` only to locate targets, and skip unrelated files.
- **Persistence rule**: append decisions, findings, facts, dead ends, and
  test baseline (green vs pre-existing failures) to the task's `notes:`
  through `scripts/task-move.sh` (`--notes` appends; never hand-edit the
  meta block) the moment you find them, read them back instead of
  re-deriving them, and store drafts in `personal/` instead of `/tmp`. A
  batch written only at the end is lost to crashes and timeouts.
- **Triage rule**: treat a pasted error as a symptom, not a diagnosis —
  reproduce it (a Digest subagent when the output is long) and find the
  failing mechanism before editing code.

User commands (Ukrainian):

- **"наступна задача"** (or a named task): run steps 1–8 below.
- **"перевірено: <name>"**: move the task to `done/` with
  `scripts/task-move.sh`.
- **"додай задачу: <text>"**: rewrite vague text into one concrete goal,
  show it, and add it to `.tasks/todo/`. The task text steers an agent,
  not a human: phrase it with `docs/agents/harness.md` and
  `writing-for-agents`. Split repo-wide or multi-area work
  (>1 session / ~3–5 files) into ordered task files in `.tasks/todo/`
  with dependencies in `notes:`.

Run steps 1–8 without stopping except for interview questions, plan
approval, and real blockers (block waiting tasks via
`scripts/task-move.sh blocked --title <t> --notes <what it waits for>`,
and never start a second task). Skills named in the steps are optional
helpers: if one is unavailable, do the step directly; this file wins on
any conflict.

1. Take the named task or the first file in `.tasks/todo/`; move it to
   `doing/` with `scripts/task-move.sh doing --title <t>`.
2. **Interview** until scope and acceptance criteria are clear
   (`@grill-with-docs`): explore the repo through Find subagents first,
   then ask only what the repo cannot answer; record answers in `notes:`.
3. **Plan** (`@to-spec`; multi-area work: `@to-tickets`): write subtasks
   in the task file (one file or behavior each). If scope outgrows one
   session, move remaining parts into new task files in `.tasks/todo/`
   and keep only the first focused slice here. Wait for design
   confirmation before editing anything except `notes:`, and create no
   separate plan/design files in the repo.
4. Implement (`@implement`), test-first where testing conventions apply.
   Fixes you discover but the task did not ask for: record them in the
   task's `notes:` and, when they are actionable work, add a
   `.tasks/todo/` task file; the diff ships what the task asked for.
5. Run `make lint` and matching tests (`make check` across multiple areas).
6. Review (`code-review`), fix findings, then commit in English — never
   commit before review, even if a skill says to. An empty diff (changes
   only in git-ignored files) skips the review agents: verify the change
   against its sources and record it in `notes:`. If a review subagent
   never reports, review inline against the same criteria and record
   that in `notes:`.
7. Move to `unverified/` (`docs/agents/task-files.md`):
   `scripts/task-move.sh unverified --title <t> --commit <hash> --files <paths> --check <text>`.
8. Stop and report in Ukrainian: changed files, checks run, and what the
   user must verify live after `./install.sh`. When the outcome is
   visual (UI layout, theme, colors, rendered config), attach the
   captured shot as an image; when the harness cannot render the client,
   the report names the gap in one line (capture and the affected
   stack: Testing).

## Autonomous mode

When prompted with `Autonomous mode` for a task already in `doing/`, work
only on that task, treat it as approved design, and run steps 4–8. A subtask
deferring to the user becomes a decision taken from evidence and recorded in
`notes:`; block only when the evidence cannot resolve it. Without an
interactive user (no question tool), record the assumption in `notes:` and
proceed.

In audit and research tasks the deliverable is findings, not tooling: audit
by reading the code (one Find subagent per area, one after another, when the
audit spans several), and build a checker only when the task itself asks for one.

If blocked on user-only information, block the task instead of waiting in chat:
1. Write concrete questions in the task body (above any --- meta block) under ## Questions.
2. Run `scripts/task-move.sh blocked --title <t> --notes <what it waits for>`.
3. Repeat the questions in Ukrainian in chat and stop (stash uncommitted
   work or note it in `notes:`).

## Agent skills

### Issue tracker

Local markdown: tasks and tickets under `.tasks/<status>/NNN-slug.md`.
See `docs/agents/issue-tracker.md`.

### Domain docs

Single-context: one `GLOSSARY.md` (terms) plus `docs/adr/` (approved
decisions) at the repo root. See `docs/agents/domain.md`.

### Task-type mapping

- Interview: `grilling`.
- Coding discipline: `karpathy-guidelines`.
- Bug fix or new module: `tdd`; unexplained failure: `diagnosing-bugs`.
- UI / visual / UX (waybar, rofi, hyprlock, control-center, menus):
  `ui-ux-pro-max` (existing style wins).
- Pre-commit review: `code-review` (Spec = task file in `.tasks/doing/`).
- Writing task files, specs, tickets, or editing `AGENTS.md` / pointer docs:
  `writing-for-agents`.
- Docs / README text: `technical-documentation`, then `stop-slop`.

## Style

Match the existing visual style (theme, matugen templates, colors, fonts,
icons, spacing, layout) and code style (shell conventions, naming, file
layout). Read a similar existing module or script before writing; ask
before deviating. Shipped comments state rules inline; agent docs
(`AGENTS.md`, `docs/agents/`) ship in the clone, so a citation pointing
outside the tree (`personal/`, a scratch dump) rots: state the fact, or
cite a tracked path.
