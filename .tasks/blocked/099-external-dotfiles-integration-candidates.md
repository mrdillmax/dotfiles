# External dotfiles: integration candidates for this repo

Collect the best ideas from the per-repo analyses (tasks created by 080,
see `personal/external-dotfiles-inventory.md`) and turn them into concrete
integration candidates for this repo. Analysis only; implementation tasks
are created after the user approves the list.

- [x] Read all per-repo analysis tasks, the inventory, and
      `personal/rice-research-insights.md` (079); collect candidate
      ideas: menu/control-center features, keybinds, installer behavior
      (install, update, removal), package replacements, tool swaps, theming,
      scripts worth adopting — anything, including small changes
- [x] For each candidate check it against the current repo (grep the tree,
      read the relevant module) and classify: already have it / worth
      adopting / not a fit (with reason)
- [x] Write the candidate list to `personal/external-dotfiles-candidates.md`:
      per item — source repo, what it does, why it fits, rough scope
- [ ] Present the list to the user and move this task to `blocked/` with
      `--notes` saying it waits for the user's approval; create one task
      file per approved item in `personal/todo/` only after the answers

Notes: last step of the research chain: 080 (repo search) -> per-repo
       analysis tasks (081-098), and 079 (Telegram/Youtube/Stow dumps + web
       ricing research) -> this. Runs after the stow-migration
       decision (074, read its notes first): installer/update/removal
       recommendations must be judged against the stow layout if that
       decision is recorded by then.
       Before creating implementation tasks, check 056-058 (dead-feature
       and optimization inventories) for overlapping findings.

---
date: 2026-12-20
notes: 080 delivered (now blocked on the user confirming the list): per-repo analysis findings will live in personal/external-dotfiles/<slug>.md, written by tasks 086-098 in todo/; the inventory is personal/external-dotfiles-inventory.md. Read both plus rice-research-insights.md.
  2026-12-20 autonomous run: deliverable written to personal/external-dotfiles-candidates.md — 55 numbered candidates (T1: 10 multi-repo-corroborated incl. 079 E-list; T2: 45 single-source verified gaps; T3: D1-D7 recorded directions) + Already-have/partial corrections + Not-a-fit reasons + suggested approval order (first wave = 10 S-scope items: 1,2,13,37,49,6,16,17,20,21,38,50). Method: read inventory + 079 insights + all 13 per-repo analyses (personal/external-dotfiles/, tasks 086-098); intermediate extract kept at personal/external-dotfiles-candidates-extract.md; every gap claim re-verified by grep over the tree. Corrections found: keybind duplicate detection ALREADY shipped (binds-cheatsheet --duplicates); electron ozone ALREADY shipped (ELECTRON_OZONE_PLATFORM_HINT=auto in modules/uwsm/env.common); firefox site-level CSS PARTIAL (chrome/userContent.css + websites/{bitwarden,github,youtube}.css exist); crash supervision PARTIAL (Restart=on-failure on swayosd/udiskie/battery-alert). Constraints recorded in the file: 056 blanket decision (menu/function model, control-center toggle-only), 074/137 stow classic layout (implemented), 058 optimization track. 056/058 legacy inventories (personal/1Legacy/) checked: no overlapping findings with candidates. Empty diff (git-ignored personal/ only): code-review agents skipped per AGENTS.md, verified against sources instead. make lint ok; scripts/check-task-files.sh ok. Waits for: user approval of the candidate list — only then create one todo/ task per approved item; two items need an explicit user decision first: window-cycle binds (absence may be deliberate, 089 caveat) and named preset palettes (097 #8 softens wallpaper-driven identity).
