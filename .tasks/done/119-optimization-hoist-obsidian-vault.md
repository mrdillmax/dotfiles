# Optimization: hoist obsidian_vault out of the install render paths

Performance slice of task 058. lib/install.sh evaluates
$(obsidian_vault) for every module file (~112 per install) in the
install_module_files loop and for every .in template in render_template,
even when the @OBSIDIAN_VAULT@ placeholder is absent — bash expands the
command substitution in ${var//pat/$(...)} regardless of a pattern match
(verified in bash; details in personal/repo-optimization-inventory.md
section B). No file path carries the placeholder today, and only one
file's content does (modules/matugen/home/.config/matugen/config.toml.in).

- [x] Guard the loop substitution with the existing @OBSIDIAN_VAULT@ path
      match, or hoist the vault value once before the loop
- [x] Guard the render_template content substitution the same way the
      @FIREFOX_PROFILE_DIR@ branch already does
- [x] Behavior check: render matugen's config.toml.in in a temporary HOME
      with and without a fake Obsidian vault directory, before and after
      the change; outputs must be byte-identical
- [x] Record the test baseline: ./tests/run.sh green BEFORE the change and
      green after it (058 scope rule); if a dry-run smoke is used, stub
      hyprctl on PATH per AGENTS.md (version -j answers a version,
      monitors answers [])
- [x] make lint; ./tests/run.sh; code-review; commit; move to unverified

Notes: split from 058 on 2026-12-12; scope confirmed by the user
2026-12-12 (behavior-neutral performance approved — see 058's
Questions). Behavior-neutral: obsidian_vault's result cannot change
mid-run, and the guards only skip substitutions that never match.
Independent of 118; run after it (118 is the smaller change).

---
date: 2026-12-20
commit: `2be014e`
files: `lib/install.sh tests/stow-link.sh`
check: 1. ./install.sh completes without errors. 2. In ~/.config/matugen/config.toml, the [templates.obsidian] output_path points at the real vault (~/Obsidian/<vault>/.obsidian/snippets/matugen.css); no literal @OBSIDIAN_VAULT@ remains under ~/.config.
done: User verified on the live host: ./install.sh completes without errors; ~/.config/matugen/config.toml [templates.obsidian] output_path points at the real vault; no literal @OBSIDIAN_VAULT@ remains under ~/.config.
notes: 2026-12-15 baseline BEFORE the change: ./tests/run.sh 68 files, 1007 passed, 2 failed — both environmental, unrelated to this task. (1) tests/greeter.sh fails only because the live session exports XDG_STATE_HOME=/home/<user>/.local/state and ~/.local/state/dotfiles/greeter.conf has ENABLED=0; running with XDG_STATE_HOME pointed at a temp dir gives 6/6 green. The lua check in the test does not override XDG_STATE_HOME. (2) tests/hypr-headless.sh fails in ai-box: /dev/dri/renderD128 is present so the test does not skip, but Hyprland aborts with CBackend::create() failed! (render node not usable inside the sandbox). Neither failure touches lib/install.sh. 'local commits not pushed' is an expected verdict string asserted in tests/update-check.sh, not a failure message. Lint is a separate step (make lint).
  2026-12-16 resumed in a fresh session: the working tree already carried the implementation (lib/install.sh guards + tests/stow-link.sh vault test), uncommitted, matching this task; verified the diff against the task checklist before continuing. An unrelated uncommitted change sits in modules/apps/home/.config/dolphinrc ([Search] What=FileContents) - left untouched and out of this task's commit.
  2026-12-16 checks after the change: behavior check PASS - rendered modules/matugen/home/.config/matugen/config.toml.in via render_template with the pre-change (git HEAD) and post-change lib/install.sh, each with and without a fake $REAL_HOME/Obsidian/FakeVault dir, same REAL_HOME path per condition (so @HOME@ does not pollute the diff); before/after outputs byte-identical in both conditions; vault resolved to FakeVault, no-vault fell back to 'Obsidian' (obsidian_vault default), @FIREFOX_PROFILE_DIR@ stubbed to 'check-profile' and resolved. make lint: ok. ./tests/run.sh AFTER: 68 files, 1010 passed, 0 failed (baseline was 1007+2 env failures; the +1 is the new stow-link vault check; hypr-headless now skips - no usable render node in this sandbox - and greeter passes 6/6, so the two baseline env failures did not reproduce this session). Harness script: /tmp/opencode/119-check/run.sh (throwaway, results recorded here).
  2026-12-16 code-review (both axes, subagents): no hard violations, spec fully implemented. Findings applied: (1) trimmed the duplicated 2-line guard comment to one line in both lib/install.sh hunks; (2) strengthened the new stow-link assertion with '! -L' (mirrors the .in-template check) because -f follows symlinks and would miss a lost templated=1. Mutation check (tests/AGENTS.md): removed 'templated=1' from lib/install.sh (copy kept at /tmp/opencode/119-check/install.sh.pre-mutation), ./tests/stow-link.sh went red (FAIL obsidian placeholder, 23 passed 1 failed), restored byte-identical, green again (24 passed 0 failed). After the fixes: make lint ok; ./tests/run.sh 68 files, 1010 passed, 0 failed.
