# Agents

Rules for working with coding agents: running a task and writing the
`AGENTS.md` files that steer agents. The task-to-skill mapping lives in
the root `AGENTS.md` ("Agent skills"); this doc explains the judgment
behind it. For document-writing technique — pointer wording, phrasing,
pruning — use the `writing-for-agents` skill.

## Working with agents

- Keep a shared language. Record terms and decisions that are hard to
  explain from the code; where they live and how skills consume them:
  `docs/agents/domain.md`. Shared language keeps names consistent and
  conversations short.
- Run work as a pipeline, not one prompt: align, spec, implement,
  review, verify — each stage with a check at its boundary. This repo's
  pipeline is the Task workflow in the root `AGENTS.md` (task-file
  format: `docs/agents/task-files.md`).
- Demand content evidence for duplication claims: an inventory cluster
  counts as duplication only when 2–3 identical consecutive lines
  appear on both sides. Identical function or option names with
  different bodies are a name match — verify bodies before designing a
  shared helper.
- One agent owns a task; subagents take its context-heavy side work. The
  main agent holds decisions, the task file, and commits. A subagent starts
  with a clean context, does one bounded job (find, verify, digest, fix,
  check), and returns a short report: raw search output and logs never
  enter the main agent's window, and the main agent re-checks only what the report
  cites. Delegate by default once a job needs more than a few tool calls;
  a one-grep lookup stays inline. Exactly one agent works at a time: the
  main agent waits while a subagent runs, and subagents run one after another,
  never in parallel, so the repo and the task file have a single writer.
  Agent teams and orchestration layers
  that split the task itself mix facts and clog contexts. The operative
  rule: root `AGENTS.md` ("Subagents").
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

- Reference a skill for repeated work instead of copying its procedure
  into the file; the root only needs to say when to reach for it.
- Personal preferences (answer language, editor habits) belong in the
  agent's user instructions; the repo file carries the team's
  agreements.
