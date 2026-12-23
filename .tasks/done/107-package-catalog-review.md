# Package catalog: review categories, host gating and default flags

The catalog marks many packages wrongly. User feedback (2026-12-10):

- The "Desktop" category holds ordinary apps (ark, obsidian, darktable, ...);
  the name suggests desktop-only, but laptops need them too. The host column
  is currently informational only ("every app is offered on every host").
- A separate "Hyprland" category is questionable: the system is Hyprland-only.
- power-profiles-daemon is host=any, default=no; it should be laptop-only and
  default there — a laptop needs it.
- Many packages the system needs are marked default=no.

- [x] Audit `packages/catalog.tsv` against real needs: categories, host
      column, default column; propose the regrouping to the user before
      editing (proposal and questions recorded in this file, 2026-12-14)
- [x] Decide whether the host column should actually filter installation
      (today informational only) — affects `lib/packages.sh`
      (select_categories/select_apps), `scripts/pkg-sync.sh` and the managed
      catalog migration; confirm with the user
- [x] Implement the agreed changes; update tests (catalog.sh, packages.sh,
      any optional-modules references) and the README docs

## Audit findings (2026-12-14, read-only; no code edited yet)

Mechanism (verified in code):

- `default=yes` only pre-checks the interactive picker (`select_apps`,
  lib/packages.sh:260-265). There is no `--all` CLI flag (install.sh:91-99
  accepts only `--dry-run`/`-h`); the menu `all` item runs the same
  interactive flow (lib/menu.sh:338). The catalog header comment "installed
  by --all" is inaccurate.
- The installer ignores the host column: `catalog_applicable`
  (lib/packages.sh:76-82) filters GPU only. The only consumer is
  `sync_packages` in scripts/sync.sh:459: required = `default==yes` and
  (`host==any` or `host==${SYNC_HOST:-desktop}`). `SYNC_HOST` is set nowhere
  else, so the sync check always assumes a desktop host.
- Task-body references are stale: `scripts/pkg-sync.sh` was removed in
  4b9b65b (replaced by `scripts/sync.sh packages`), and no catalog migration
  exists — migrations/ only holds 0001-managed-tsv-v2.sh for managed.tsv
  (installed-file tracking, unrelated to the catalog). Affected code is
  lib/packages.sh + scripts/sync.sh + tests + docs.
- Module `PACKAGES` install independently of catalog defaults:
  `add_module_packages` (lib/install.sh:726-740) adds every selected
  module's PACKAGES, and every module installs by default (OPTIONAL never
  excludes; battery is skipped without BAT*, lid skipped on desktop —
  lib/modules.sh:24-27). So power-profiles-daemon (battery),
  hyprlock/hypridle/brightnessctl (idle/greeter/osd), swayosd (osd),
  hyprsunset (nightlight), python-gobject/gtk-layer-shell (hypr-float),
  wf-recorder (recorder), rofimoji (emoji), hyprshutdown/hyprsysteminfo
  (hyprtools), vmtouch/profile-sync-daemon/preload (ram-cache) already land
  via modules. Catalog defaults affect picker pre-selection and the sync
  required list only; module packages bypass both picker and gating.
- `jq` has no catalog row but is required by the hypr, monitor-profiles and
  mouse-sensitivity modules → `sync.sh packages` reports "installed but not
  listed" on every installed host.
- Catalog stats: 277 rows, 21 categories; host values any=242, desktop=35
  (all 35 inside the Desktop category), laptop never used; rows 209-283
  were appended out of order (no longer grouped by category).
- Tests pin the current state: tests/catalog.sh (openssh=no, font defaults),
  tests/packages.sh:32-36 (a host=desktop row applies on a laptop),
  tests/optional-modules.sh (module-dependency packages opt-in/default).
  Flipping a default or adding gating means updating those pins (subtask 3).

## Proposal (awaiting approval — no edits until the user confirms)

Q1 — categories:

  a. Rename `Desktop` → `Apps` (45 rows; the name stops suggesting
     desktop-only, which the user feedback objects to).
  b. Keep `Hyprland` (31 rows: compositor + Wayland session stack) and
     merge `Session` (3 rows: hypridle, hyprlock, hyprshutdown) into it →
     20 categories. Merging Hyprland into System would leave System ~94
     rows; not recommended.
  c. Move the misplaced trailing rows: hyprsunset Desktop→Hyprland ("blue
     light filter for Hyprland"); swayosd Desktop→System (daemon with a
     systemd unit). The other trailing rows (brightnessctl,
     profile-sync-daemon, udiskie, wf-recorder, Media/Drivers blocks,
     pi-hole-web, hyprsysteminfo, rofimoji) keep their categories; restore
     the file's grouping and ordering while editing (TSV column order kept).

Q2 — host gating (the core decision):

  Make the host column actually filter the installer picker
  (`catalog_applicable` compares host as well as GPU; a `host=laptop` row
  is offered only on laptops). Recommendation: yes.

  - With gating, "power-profiles-daemon laptop-only and default there"
    becomes expressible (host=laptop + default=yes), consistent with the
    battery module, which installs only on hosts with a battery. Without
    gating, default=yes + host=any would pre-select it on desktops too.
  - Gating only hides rows from the picker; module packages bypass it
    (add_module_packages), so nothing blocks a manual or module install.
  - Consequence: the 35 `host=desktop` rows in Desktop→Apps flip to `any`
    (laptops need them — the user feedback). The "desktop applications stay
    available on a laptop" test (tests/packages.sh:32) stays true via
    host=any, but its direct `catalog_applicable desktop any` call must be
    rewritten for gating.
  - Related small fix: scripts/sync.sh assumes `SYNC_HOST:-desktop`; detect
    the host like install.sh does (detect_host_type, lib/monitors.sh:23) so
    the required list matches the real host. Include in this task or defer?

Q3 — default flips (system needs, currently `no`). Recommended `yes`:

  - power-profiles-daemon (with Q2: host=laptop) — explicit user feedback
  - hyprlock, hypridle — the repo configures both (modules/idle, greeter)
  - brightnessctl (with Q2: host=laptop) — osd/idle modules need it on
    laptops with a backlight
  - jq — new row `jq  System  pkg  yes  any  any` (fixes the sync drift)

  Stay `no` (test-pinned or genuinely optional): openssh (tests/catalog.sh);
  wf-recorder, rofimoji, hyprshutdown, hyprsysteminfo, python-gobject,
  gtk-layer-shell (tests/optional-modules.sh; installed via modules anyway);
  btrfs snapshot stack (btrfs-progs, snapper, snap-pac, grub-btrfs,
  grub-hook, compsize — arch-install allows ext4, restore.sh skips without
  snapper).

  Needs a user decision: bluez/bluez-utils — waybar has a bluetooth module
  and the control center a --bluetooth action, but not every host has BT
  hardware (hardware gating is module_pkg_needs' job, not the catalog's).
  Flip to `yes` or keep opt-in?

## Questions

1. Q1 category regrouping (a/b/c): approve, or which adjustments?
2. Q2 host gating: yes or no? Include the sync.sh host-detection fix now or
   defer it?
3. Q3 default flips: approve the recommended set? bluez/bluez-utils yes or
   no? btrfs stack yes or no?

---
date: 2026-12-18
commit: `ad7c627`
files: `packages/catalog.tsv lib/packages.sh scripts/sync.sh tests/catalog.sh tests/packages.sh README.md README.uk.md docs/arch-install.md docs/arch-install.uk.md`
check: Run ./install.sh and open the Packages step: the Desktop category is now Apps, there is no Session tab (hyprlock/hypridle/hyprshutdown/hyprsunset live in Hyprland); on a laptop power-profiles-daemon and brightnessctl are listed and pre-checked, on a desktop they are hidden; ./scripts/sync.sh packages counts the required list for the real host (no SYNC_HOST).
done: User verified live (2026-12-18): Packages step shows Apps instead of Desktop, no Session tab (hyprlock/hypridle/hyprshutdown/hyprsunset in Hyprland); power-profiles-daemon and brightnessctl listed and pre-checked on laptops only; ./scripts/sync.sh packages counts required for the real host. bluez/bluez-utils stay no and the btrfs stack stays no per the user's answers.
notes: Optimization task 131 (todo/) removes the dead CATEGORY_ARG/APPS_ARG/PACKAGES_ARG override branches in lib/packages.sh (select_categories/select_apps argument-driven early returns; no production path sets them, no test uses them). The catalog review should not reintroduce argument-driven selection; the interactive/menu paths stay.
  Waiting on user answers to ## Questions in the task body (no code edited yet). (1) Q1 category regrouping: Desktop->Apps rename, Session merged into Hyprland, hyprsunset->Hyprland, swayosd->System, restore file ordering. (2) Q2 host gating: make the host column filter the installer picker (recommended yes) + flip the 35 Desktop host=desktop rows to any + optional sync.sh host-detection fix (SYNC_HOST:-desktop today; detect_host_type lives in lib/monitors.sh:23). (3) Q3 default flips: power-profiles-daemon (+host=laptop), hyprlock, hypridle, brightnessctl (+host=laptop), new jq row recommended yes; bluez/bluez-utils and the btrfs snapshot stack need a user decision. Audit facts (2026-12-14, read-only): host column ignored by the installer (catalog_applicable filters GPU only, lib/packages.sh:76-82); sole consumer scripts/sync.sh:459 (required = default==yes && host matches SYNC_HOST:-desktop, set nowhere else). Task-body refs stale: pkg-sync.sh removed in 4b9b65b (now scripts/sync.sh packages); no catalog migration exists (migrations/ = managed.tsv v2 only). default=yes = picker pre-check only; no --all CLI flag (install.sh:91-99); catalog header comment inaccurate. Module PACKAGES install independently of catalog defaults and bypass picker/gating (add_module_packages, lib/install.sh:726-740; every module installs by default; battery skipped without BAT*, lib/modules.sh:24-27) — power-profiles-daemon/hyprlock/hypridle/brightnessctl/swayosd/hyprsunset/wf-recorder/rofimoji/hyprshutdown/hyprsysteminfo/python-gobject/gtk-layer-shell/vmtouch/profile-sync-daemon/preload already land via modules. jq missing from catalog (required by hypr/monitor-profiles/mouse-sensitivity modules) -> sync.sh drift report. Stats: 277 rows, 21 categories; host any=242/desktop=35 (all in Desktop), laptop unused; rows 209-283 appended out of order. Tests pin current state: tests/catalog.sh, tests/packages.sh:32, tests/optional-modules.sh — update pins in subtask 3.
  User answers (2026-12-18): (1) Q1 category regrouping approved as proposed (Desktop->Apps, Session merged into Hyprland, hyprsunset->Hyprland, swayosd->System, restore file ordering). (2) Q2 host gating approved; sync.sh host-detection fix included now; host=laptop only for power-profiles-daemon and brightnessctl (answer 'ок, только ... і brightnessctl' matches the (+host=laptop) annotations in the proposal). (3) Q3 recommended default flips approved (power-profiles-daemon, hyprlock, hypridle, brightnessctl, new jq row); btrfs stack stays no; bluez/bluez-utils keep no (no explicit flip requested; status quo, flagged in the final report).
  Implementation complete (2026-12-18). Changes: packages/catalog.tsv rebuilt — Desktop->Apps, Session->Hyprland, hyprsunset->Hyprland, swayosd->System, rows regrouped by category in CATEGORY_ORDER order and sorted alphabetically (278 rows); 35 host=desktop rows -> any; power-profiles-daemon/brightnessctl host=laptop + default=yes; hyprlock/hypridle default=yes; new jq row (System, yes, any); header comments corrected (--all does not exist; host now gates). lib/packages.sh: CATEGORY_ORDER updated (Apps, Session removed); catalog_current_host() added; catalog_applicable() gates on HOST_NAME plus GPU. scripts/sync.sh: sources lib/monitors.sh; sync_packages uses HOST_NAME/detect_host_type instead of SYNC_HOST:-desktop (SYNC_HOST removed everywhere). tests/packages.sh: gating assertions rewritten for HOST_NAME=laptop (any/laptop/desktop rows + GPU filter kept). tests/catalog.sh: pins added (laptop defaults, hyprlock/hypridle default, jq row, Session->Hyprland, host vocabulary any/laptop). tests/optional-modules.sh needed no change (its pins unaffected). Docs: 21->20 categories in README(.uk) and arch-install(.uk); tool-docs/hyprsunset.md category ref fixed (git-ignored). Baseline: make lint ok; tests catalog/packages/optional-modules green (25+11+34 passed); make check: lint ok, test ok (full suite), doctor ok, audit FAIL pre-existing (docs/agents/tool-docs/hypr-helpers.md:80 allow_empty_password — git-ignored tooling, recorded in tasks 152/154/157/160/164, fix filed as todo/167). Smoke: ./scripts/sync.sh packages runs on this desktop host: 278 listed, 157 required. Conversion verified field-by-field vs the old catalog: 48 category diffs, 37 host diffs, 4 default diffs, jq added only; role/gpu/description untouched; no rows lost.
  Mutation check (Check subagent, 2026-12-18): (1) lib/packages.sh catalog_applicable gating line replaced with ':' -> tests/packages.sh RED with exactly 'FAIL a host=desktop package was offered on a laptop' (5 passed, 1 failed); restored from /tmp/opencode/107-packages.sh.bak, diff identical, trailing newline kept, GREEN 6 passed 0 failed. (2) packages/catalog.tsv brightnessctl host laptop->any -> tests/catalog.sh RED with exactly 'FAIL brightnessctl is not a laptop default: yes|any' (24 passed, 1 failed); restored from /tmp/opencode/107-catalog.tsv.bak, diff identical, GREEN 25 passed 0 failed. Both files byte-identical to the pre-mutation working tree after restore; no other edits, no commits.
  Code review (2026-12-18, two parallel read-only agents): Spec — 0 missing/partial/scope-creep/wrong; every Q1/Q2/Q3 item verified against the diff (field-by-field catalog comparison 48 category/37 host/4 default diffs + jq only; tests 25/6/34 green; docs pairs updated). Standards — 0 hard violations; 5 judgement calls with dispositions: (1) sync_packages inline gate duplicates catalog_applicable and omits the GPU filter (pre-existing divergence; on a GPU-non-matching host sync over-counts required) — out of task 107's approved scope (host detection only), filed as todo/169-sync-packages-share-applicability.md; (2) category count '20' hardcoded in four prose docs — kept, drift risk noted; (3) tests/catalog.sh repeated awk/pass-fail shape — kept, matches the file's existing style; (4) tests/packages.sh repeated if/else blocks — kept, matches existing test style; (5) HOST_NAME:-$(detect_host_type) is now the fourth copy of the fallback — kept per reviewer ('matches existing convention').
