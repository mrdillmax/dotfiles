# Architecture overview and make-target reference

`docs/architecture.md`: how the pieces fit — installer (`install.sh`) →
`lib/` functions → `modules/` linked into `$HOME`; profiles (GPU) and hosts
split; matugen theming flow; migrations via VERSION; test layers. Plus a
reference for the `Makefile` targets (`make help` output is the source of
truth — document what it prints).

- [ ] `docs/architecture.md` maps installer → lib → modules → rendered
  `$HOME`, with pointers to ADRs for each significant decision
- [ ] Makefile targets documented (lint/test/check/audit/doctor/hooks per
  `Makefile` help section) — section in architecture.md or its own file,
  settle the placement here
- [ ] Every path and command referenced verified to exist

---
notes: Blocked by: 185 (glossary vocabulary). Blocks: 187.
