# Repo optimization: inventory and scope confirmation

Planning task for the repo-wide optimization (split from the old combined
task). This task inventories and confirms scope only; it implements nothing.

- [x] Confirm scope with the user at pickup (performance vs. cleanliness vs.
      both; what counts as "optimization" for them; which areas are
      off-limits) — answered 2026-12-12, see Questions below
- [x] Inventory the code by area (`install.sh`, `scripts/`, `modules/`,
      `tests/`, `migrations/`, `system/`, Lua configs) and mark candidates:
      dead code, duplication, slow patterns (hot paths: hyprland.lua load
      time, waybar/polling scripts, subprocess calls in loops, redundant
      greps), style drift — recorded in
      personal/repo-optimization-inventory.md
- [x] Record the inventory and the confirmed scope in this file's Notes
      (inventory in personal/repo-optimization-inventory.md; scope =
      conservative assumption below, pending confirmation)
- [x] Split the approved areas into separate task files in `personal/todo/`
      (118 dead functions, 119 obsidian_vault hoist; dependency order in
      their Notes; structural dedup NOT tasked — unapproved)

## Questions (answered by the user 2026-12-12)

1. Scope — confirmed: "anything that makes the repo cleaner, simpler or
   faster, as long as user-visible behavior stays the same."
2. Structural deduplication — approved: yes, one task per duplication
   cluster (filed as 125-130). Keep a copy only where merging would
   break module self-containment or add indirection for no gain, and say
   why.
3. No off-limits areas. When a change affects another task (121, 113,
   115, 123 and so on), add a note to that task describing what moved,
   was renamed or removed. Monitor layout functionality must remain
   available for 121.

Global rule for every split task (user, 2026-12-12): tests covering the
behavior exist and pass before the refactor, and still pass after it.

Notes: single planning task for now (old combined optimization task, split
       2026-12-07); the area tasks are created by this task's agent after
       scope confirmation. Runs after the dead-feature work (056-057) so
       approved dead-code removals do not collide; overlaps with the
       test-audit and docs tasks — re-read their Notes first. Behavior
       changes are never part of "optimization" without explicit approval.

---
date: 2026-12-12
commit: `none`
files: `none`
done: Inventory recorded in personal/repo-optimization-inventory.md, scope confirmed by the user 2026-12-12 (behavior-neutral performance + cleanliness; structural dedup approved, one task per cluster), split into todo/118, /119 and dedup clusters /125-/130; no repository code changed.
notes: 2026-12-11 pre-inventoried dead-code candidates (056 inventory, personal/dead-feature-audit.md section 3): zero-reference functions — catalog_default_categories (lib/packages.sh:56), catalog_current_host (:65), catalog_all_packages (:105), app_category_label (:143), dns_warnings (lib/dns.sh:112), menu_menu_names (lib/menu.sh:434), read_monitors (modules/monitor-profiles/home/.local/bin/monitor-profiles.sh:129); test-only — firefox_profile_root (lib/firefox.sh; removal tied to the 054/055 test rework). Method and caveats in the audit file; re-verify each body before deleting. Branch/mode-level dead code still needs this task's area sweep.
  Inventory 2026-12-12: full area sweep recorded in personal/repo-optimization-inventory.md (dead code, hot paths, duplication, style drift, other-task ownership). Key findings: (1) 7 zero-ref functions re-verified still dead (bodies to re-check at removal); (2) lib/install.sh:49,129 evaluate $(obsidian_vault) per file (~112/install + per .in template) even when the placeholder is absent - bash expands the replacement regardless of match; hoist = the one real perf win; (3) hyprland.lua, waybar, sleep loops, greps: all clean, no action; (4) duplication is deliberate (module self-containment) or structural (audit/doctor helpers, gamemode/hypr-float) - needs explicit approval; (5) no dead scripts found; module modes are interface per 056 blanket decision. Pending: user scope confirmation, then split approved areas into todo/ tasks.
  2026-12-12 autonomous run: inventory complete (personal/repo-optimization-inventory.md), split done on a conservative premise (behavior-neutral only): created todo/118 (seven dead functions) and todo/119 (obsidian_vault hoist). Waits for the user to answer 058's Questions (scope premise, structural-dedup approval, off-limits additions) and to close this no-commit task (precedent: 056).
  2026-12-12 (060 audit): branch/mode-level dead state — install.sh:29-44 initialises DO_SYSTEM, FORCE, WALLPAPER_ARG, IFACE_ARG, AUTOLOGIN_USER_ARG, CURSOR_ARCHIVE_ARG, CURSOR_THEME_ARG, CURSOR_SIZE_ARG, CATEGORY_ARG, APPS_ARG, PACKAGES_ARG, KERNEL_LEVEL_ARG; in production nothing ever sets DO_SYSTEM/FORCE to non-default (only tests set them via env), so the system-file branches in lib/restore.sh:193 and lib/uninstall.sh:122 are unreachable from any entry point, and the *_ARG reads (lib/packages.sh, lib/cursor.sh, lib/kernel.sh, lib/system.sh) only fire under the diagnose-picker harness or tests. Verify each before removing: either wire a menu/control-center entry that sets them or delete the branches. See also 112's Notes (hint strings pointing at these dead paths).
