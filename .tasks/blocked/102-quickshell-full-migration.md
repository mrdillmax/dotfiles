# Quickshell: full UI-layer migration (next version)

Migrate the repo's UI layer (bar, launchers, control center, OSD, menus) to
Quickshell (https://quickshell.org/) as the "next version" of the dotfiles.
Umbrella task: when it starts, it creates the ordered slice tasks in
`personal/todo/` (the 080 -> 099 pattern); do not start it before the
user says so.

## Scope

- Candidates (grep `packages/catalog.tsv` and `modules/` before deciding):
  waybar (Bar, main), rofi (Launcher, main), fuzzel (Launcher, alt),
  rofimoji, swaync (Notifications, alt); modules: `waybar`, `rofi`,
  `control-center`, `osd`, `theme-menu`, `emoji`, `hypr-float` taskbar;
  hyprlock/hyprpaper stay unless the inventory says otherwise.
- Quickshell is not a package yet: the first slice adds it to
  `packages/catalog.tsv` and vendors nothing without a `THIRD_PARTY.md`
  entry.

## Subtasks

- [ ] Inventory: every UI component the repo ships (module + catalog row),
      what it does, and its Quickshell equivalent (bar, launcher, OSD,
      notification daemon, menus); classify replace / keep / drop; present
      the list to the user and move to `blocked/` until approved.
- [ ] Agent docs for Quickshell via the `writing-for-agents` skill, same
      requirements as 085 (terse, verification stamps, grep-friendly
      layout, index): types/API from
      https://quickshell.org/docs/v0.3.2/types/ verified against the
      installed version; stored in the 085 docs directory (`docs/agents/`)
      next to the other tool references.
- [ ] Feasibility spike for the first component (the bar): a minimal
      Quickshell shell rendered in a temp `$HOME`; decide the module layout
      (suggest `modules/quickshell/`) and the matugen color integration.
- [ ] Create one ordered slice task per migrated component in
      `personal/todo/` (id after this one), dependency on the previous
      slice recorded in `notes:`; each slice updates installer, tests, and
      removes the replaced module only after the user verifies live.

## Notes

Ordering (user, 2026-12-10): this is the "next version" — it starts only
after the debugging/optimization chain (049-055 audits, 056-058
dead-feature and optimization inventories) and the current UI slices
(081-084 hypr-float) are done. Same queue as the external-repos search
(080) and its chain (099); that chain's candidates may already include
Quickshell-based setups, so read `personal/external-dotfiles-inventory.md`
and 099's candidates before the inventory subtask. The stow decision (074)
affects installer changes in every slice. Docs entry point:
https://quickshell.org/docs/v0.3.2/types/ — v0.3.2 docs lag the installed
version, so verify every fact against the installed Quickshell (085 rule).
