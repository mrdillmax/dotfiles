# Final report attaches a rendered shot of visual changes

The user reviews changes by eye; today the report describes them in text.
Task 168 builds the capture harness (headless gamescope session -> PNG);
this task makes the report show that PNG to the user, not just name the
change.

Goal: when a task's outcome is visual (UI layout, theme, colors, rendered
config), the final report (Task workflow step 8) attaches the captured
screenshot as an image; non-visual tasks keep the textual report.

- [x] State the rule in one canonical place for report guidance (root
      AGENTS.md Task workflow step 8 or docs/agents/task-files.md —
      wherever 168's workflow-rule subtask records its own rule; keep one
      statement and point from the other).
- [x] Positive wording: "attach the shot when the outcome is visual";
      when the harness cannot render the client (waybar until gamescope
      ships zxdg_output_manager_v1), the report names the gap in one line.
- [x] make lint + tests/check-task-files.sh; docs/agents/ is git-ignored,
      so an empty diff skips the review agents per AGENTS.md; move to
      unverified with the on-disk check.

---
date: 2026-12-19
commit: `none`
files: `AGENTS.md`
check: On disk: open AGENTS.md, Task workflow step 8 — the report rule now says: when the outcome is visual (UI layout, theme, colors, rendered config), attach the captured shot as an image; when the harness cannot render the client, the report names the gap in one line; pointer '(capture and the affected stack: Testing)' to the canonical 168 rule. The Testing-section bullet and docs/agents/task-files.md are unchanged (one statement of capture/gap mechanics). Live behavior shows up only in the next visual task's report.
notes: Depends on 168 (todo/168-ui-visual-selfcheck-headless-shots.md):
  the shot comes from its harness; the rule text can land before the
  harness, the live check cannot. User decisions 2026-12-19: separate task
  with a dependency on 168; the visual is the rendered result as an image,
  not a diff.
  Design decision (canonical place): task 168's notes pin the workflow rule to the root AGENTS.md Testing-section bullet and say 175's attach-to-report rule points there; so the attach rule lands in Task workflow step 8 (report guidance) with a pointer to Testing for capture mechanics + affected stack, no second statement in docs/agents/task-files.md (it carries no report guidance). Wording per task body: positive 'attach the shot when the outcome is visual'; gap branch names the gap in one line without restating the waybar/gamescope details (single source: Testing bullet + docs/agents/tool-docs/gamescope.md).
  Done (2026-12-19): step 8 of Task workflow (root AGENTS.md) carries the attach rule; empty diff (AGENTS.md git-ignored) so review agents skipped per step 6 — verified against sources: positive wording + one-line gap naming match the task's checkbox 2; canonical place matches 168's notes ('task 175 points there for the attach-to-report rule'); no second statement added to docs/agents/task-files.md (it carries no report guidance, checked whole). Task body's waybar/zxdg example is covered by the Testing bullet, which after 168 names the full layer-shell stack (rofi, waybar, hyprlock, control-center menus) and the frame-presentation gap — step 8 points there instead of restating. Checks: make lint ok; bash tests/check-task-files.sh 13 passed 0 failed (test file has no +x, invoked via bash like the suite); ./scripts/check-task-files.sh on the live tree: ok; git status clean. Dependency 168 is in unverified/ (commit 44b1d0f, harness on disk); the live attach can only be observed in a real visual task's report.
