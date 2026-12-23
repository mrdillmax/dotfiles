# AGENTS sources: condense personal/AGENTS/ into one lean agent spec

Rewrite the three source files in `personal/AGENTS/` (mattpocock.md,
Statya.md, Video.md — how to use agents, how to write AGENTS files, how to
give instructions) into one concise agent-facing reference the agents consult
on demand: only what an agent actually needs, no filler, no bloat, no
repeats. Mandatory tool: the `writing-for-agents` skill.

- [x] Read all three sources; extract the real rules (agent usage, writing
      AGENTS files, giving instructions) and separate them from exposition
- [x] Check overlap with the repo's existing agent docs (root `AGENTS.md`,
      `modules/AGENTS.md`, `docs/`): keep the new doc a single source of
      truth, point at what already lives in the repo instead of copying it
- [x] Decide placement and the pointer agents reach it through (confirm with
      the user)
- [x] Write the condensed doc with `writing-for-agents`: information
      hierarchy, progressive disclosure, pruning, leading words, positive
      phrasing
- [x] make lint; code-review; commit; move to unverified.md

## Plan (2026-12-10)

Decisions (confirmed with the user):

- Placement: `docs/agents.md` (top-level docs file, peer of
  `docs/task-files.md`).
- Pointer: one new bullet in the root `AGENTS.md` reading rules, same
  pattern as the existing ones ("<topic> (<paths>): read <doc>").
- Sources stay untouched in `personal/AGENTS/` (git-ignored); the new doc
  is self-contained, in English, committed under `docs/`.

Doc shape: flat reference, three sections matching the source themes,
rules only (~60-90 lines):

1. Working with agents — align before building (interview the user via
   `grilling` before implementing); shared language (point at
   `docs/agents/domain.md` for GLOSSARY/ADR usage); feedback loops (types,
   lint, tests; `tdd` red-green; `diagnosing-bugs`); design attention
   (deep modules, `codebase-design`); a pipeline instead of one-shot magic
   prompts (design -> spec/tasks -> implement -> review -> checks); one
   agent plus subagents for parallel clean-context work (research, review),
   no agent teams/orchestrators; minimal harness: each tool solves one
   problem, verify necessity empirically (ask the agent whether it manages
   without the tool), standard search (grep/glob) instead of RAG/vector
   indexes, hooks only for lifecycle events (session end), not after every
   action. Task->skill mapping stays in the root `AGENTS.md` "Agent skills"
   section; the doc points there instead of repeating the list.
2. Writing AGENTS files — entry point: purpose, shared conventions,
   pointers that carry a read condition; progressive disclosure (details in
   separate docs; a pointer without a condition is just a path); keep only
   live rules, decisions and reasons the code does not show, unusual
   launch steps; the environment is a source of truth (no repo snapshot);
   one canonical place per rule; nested `AGENTS.md` adds local rules only;
   reference skills for repeated work; cleanup pass (contradictions, stale
   entries, no-op instructions like "write quality code"; task-specific
   requirements live in the task). Pointer/structure craft points at the
   `writing-for-agents` skill.
3. Giving instructions — role assignment ("you are a senior architect") is
   a no-op; specific, context-scoped wording changes behaviour; positive
   phrasing (state the target behaviour; prohibition only as a hard
   guardrail paired with the positive target); where an instruction lives
   (system prompt, file, per-prompt) does not change how the agent reads
   it, so keep one place.

Overlap mapping (point, do not copy): skill mapping -> root `AGENTS.md`
"Agent skills"; task workflow -> `docs/task-files.md`; domain docs ->
`docs/agents/domain.md`; doc craft -> `writing-for-agents` skill.

Steps:

1. Write `docs/agents.md`.
2. Add the pointer bullet to root `AGENTS.md`.
3. `make lint` + tests; `code-review`; commit; move to `unverified/`.

Notes: user request (2026-12-06), rewritten as a concrete goal. The sources
       are git-ignored (`personal/`), so the rewritten doc must be
       self-contained and committed under `docs/`. The task agent must load
       the `writing-for-agents` skill before writing (fresh context will not
       have this session's copy).

---
date: 2026-12-10
commit: `dd049dd`
files: `AGENTS.md docs/agents.md`
check: Прочитати docs/agents.md і новий bullet у reading rules root AGENTS.md; за бажання — запитати fresh agent session поради щодо AGENTS.md і переконатися, що pointer приводить до цього doc.
done: Verified live by the user: docs/agents.md reads well and the root AGENTS.md pointer reaches it; task closed.
notes: 2026-12-10: sources read and distilled (mattpocock.md = skills repo README: grilling/shared language/feedback loops/design; Statya.md = AGENTS.md writing rules; Video.md = 7 anti-practices: no roles, no magic prompts, no init-bloat, minimal tools, no RAG, lifecycle-only hooks, no teams). Overlap checked: root AGENTS.md (skills mapping, task workflow), docs/task-files.md, docs/agents/{domain,issue-tracker}.md, modules/AGENTS.md — new doc points at them, copies nothing. User confirmed: placement docs/agents.md, pointer = new bullet in root AGENTS.md reading rules. Plan written in the task body; waiting for design confirmation.
  2026-12-10: docs/agents.md written (3 sections: working with agents / writing AGENTS files / giving instructions) + pointer bullet in root AGENTS.md reading rules. make lint ok; ./tests/run.sh 636/636 green (baseline). code-review (Standards + Spec subagents) running on the uncommitted diff.
  2026-12-10: code-review done (Standards+Spec subagents); fixed: trailing newline, removed grilling/tdd/diagnosing-bugs/domain-modeling/codebase-design inline mentions (root AGENTS.md is the single source for the skill mapping), added docs/task-files.md pointer, reworded the duplicated one-place bullet and 'load to remove'. Committed dd049dd; make lint ok; full suite 636/636 green before the doc polish (markdown-only after, no test covers docs).
