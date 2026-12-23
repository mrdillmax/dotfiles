# Optimization: remove the seven zero-reference functions

First slice of task 058 (behavior-neutral cleanliness). The functions
were re-verified dead on 2026-12-12 — zero references repo-wide, each
occurrence is its own definition (see
personal/repo-optimization-inventory.md section A).

- [x] Re-verify each function body and its zero references before
      deleting (grep -w the name across the repo, excluding personal/)
- [x] Remove catalog_default_categories, catalog_current_host,
      catalog_all_packages, app_category_label from lib/packages.sh
- [x] Remove dns_warnings from lib/dns.sh, menu_menu_names from
      lib/menu.sh, read_monitors from
      modules/monitor-profiles/home/.local/bin/monitor-profiles.sh
- [x] Leave firefox_profile_root alone (test-only; owned by the 054/055
      test rework)
- [x] Record the test baseline: ./tests/run.sh green BEFORE removal and
      green after it (behavior-neutral by construction; no new tests
      needed — the suite is the coverage, per the 058 scope rule)
- [x] make lint; ./tests/run.sh; code-review; commit; move to unverified

Notes: split from 058 on 2026-12-12; scope confirmed by the user
2026-12-12 (behavior-neutral cleanliness approved — see 058's
Questions). Removal is behavior-neutral by construction (no callers),
but the audit counted references only: read each body first.
Independent of 119 (disjoint files); run 118 first (pre-inventoried
list, smallest change).

---
date: 2026-12-20
commit: `4924639`
files: `lib/packages.sh lib/dns.sh lib/menu.sh modules/monitor-profiles/home/.local/bin/monitor-profiles.sh`
check: make lint ok; ./tests/run.sh 1007 passed, 2 pre-existing env failures (greeter.sh, hypr-headless.sh), unchanged from baseline; code-review Standards/Spec found only a stale comment, fixed before commit
done: User verified live 2026-12-20: dead functions gone, installer loads libs, behavior neutral; catalog_current_host re-added later by ad7c627 as a real catalog feature.
notes: Optimization task 131 (todo/) also touches lib/packages.sh: it removes the dead CATEGORY_ARG/APPS_ARG/PACKAGES_ARG override branches (select_categories/select_apps early-return paths) and the matching scripts/diagnose-picker.sh inits. Run 118 first (smaller, function-level); 131's hunks sit elsewhere in the same file.
  Baseline 2026-12-15: ./tests/run.sh 1007 passed, 2 failed, both pre-existing/environmental: greeter.sh (lua STARTS=0) and hypr-headless.sh (CBackend::create failed on /dev/dri/renderD128). All seven functions re-grepped: single definition each, zero callers.
  code-review: both axes flagged the leftover read_monitors doc comment above mode_of; deleted it before commit.
