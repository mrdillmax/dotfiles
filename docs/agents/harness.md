# Agents

Rules for working with coding agents: running a task, writing the
`AGENTS.md` files that steer agents, and phrasing the instructions inside
them. The task-to-skill mapping lives in the root `AGENTS.md` ("Agent
skills"); this doc explains the judgment behind it.

## Working with agents

- Align before building. Interview the user about the plan and design
  and record the decisions before implementing: misalignment is the
  costliest failure mode, and each design branch ends in a question
  answered or a decision written down.
- Keep a shared language. Record terms and decisions that are hard to
  explain from the code; where they live and how skills consume them:
  `docs/agents/domain.md`. Shared language keeps names consistent and
  conversations short.
- Run work as a pipeline, not one prompt: align, spec, implement,
  review, verify — each stage with a check at its boundary. This repo's
  pipeline is the Task workflow in the root `AGENTS.md` (task-file
  format: `docs/agents/task-files.md`).
- Keep a tight feedback loop: types, lint, tests. Build one vertical
  slice at a time, red first; without a loop that goes red on the
  change, the agent flies blind.
- Care about the design every day: deep modules — a lot of behavior
  behind a small interface, tested through that interface. Agent speed
  compounds entropy, so design is the brake.
- One agent owns a task. Parallel side work (review) runs as a subagent
  with a clean context; agent teams and orchestration mix facts and
  clog contexts.
- Keep the harness minimal: each tool, skill, or hook solves one
  problem, and you add one only after measuring that the agent fails
  without it — ask the agent to attempt the task without the tool
  first. Standard search (grep, glob, reading files) beats RAG and
  vector indexes for a repo of this size. Hooks earn their place at
  lifecycle boundaries (session end), not after every action.
- Watch for sediment: every harness component assumes the model cannot
  do something alone, and models improve. Re-check old assumptions when
  a model generation changes; a component that no longer changes
  behavior is dead weight: remove it.

## Writing AGENTS files

An `AGENTS.md` is the entry point into a project: enough to start work
and pointers to the details.

- State the project's purpose, the shared conventions, and pointers
  whose wording carries a read condition: "for X, follow Y," not "docs
  live in Y." A link alone loads nothing; the condition is what makes
  the agent open the file.
- Disclose details progressively: language rules, review procedure, and
  deploy quirks live in their own docs, reached when the task touches
  them. Inline what every branch needs; push down what only some
  branches reach.
- Keep only live rules: decisions and reasons the code does not show,
  unusual launch steps, constraints whose absence breaks the work. The
  environment is a source of truth too — a directory listing or a
  settings recap goes stale and caches what a lookup already answers.
- Keep one canonical place per rule. A nested `AGENTS.md` adds its
  area's specifics; a convention copied everywhere gets updated in one
  place and goes stale in the rest.
- Reference a skill for repeated work instead of copying its procedure
  into the file; the root only needs to say when to reach for it.
- Personal preferences (answer language, editor habits) belong in the
  agent's user instructions; the repo file carries the team's
  agreements.
- Run a cleanup pass now and then: find contradictions, stale entries,
  and instructions with no observable action ("write quality code");
  split shared rules from area rules; move a one-task requirement back
  into its task.

For pointer wording, information hierarchy, and pruning technique, use
the `writing-for-agents` skill.

## Giving instructions

- Skip role assignment ("you are a senior architect"): studies show no
  measurable effect. Spend the words on the specific situation instead.
- Scope instructions to the case at hand: "in this change, keep the
  config parsing" beats the blanket "never touch the config".
- State the target behavior positively — "ask before deleting files" —
  and keep a bare prohibition only as a hard guardrail you cannot
  phrase positively.
- Placement is not magic: an instruction reads the same from a system
  prompt, an `AGENTS.md`, or a chat message. Spend the attention on the
  wording, not on where the text sits.
