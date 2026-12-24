# Header comments: scripts/ (full pass)

Every `scripts/*.sh` gets a header comment in the existing `audit.sh` /
`doctor.sh` style: purpose, inputs/outputs, gotchas. Full pass over all
scripts, not only the weak ones.

- [x] Header audit and rewrite for every file in `scripts/`
- [x] Comments state rules inline; claims about external tools verified
  against the tools themselves (AGENTS.md external-options rule)
- [x] `make lint` passes

---
date: 2026-12-24
commit: `5930684`
files: `scripts/diagnose-picker.sh scripts/dns-check.sh scripts/modules-doc.sh .tasks/doing/188-header-comments-scripts.md .tasks/todo/205-doctor-waybar-reload-condition.md`
check: Comments-only change, nothing visible live. Confirm the touched scripts still run on the host: scripts/dns-check.sh reports the chain, scripts/modules-doc.sh --check passes.
notes: Blocked by: 185 (glossary vocabulary). Blocks: none. Split from a
  single comment task into scripts/ + lib/ per user decision 2026-12-23.
  185 done (committed, in unverified/): GLOSSARY.md present, blocker lifted. Current state: all 12 scripts already carry headers (task 060 comment rewrite); this pass audits each against purpose/inputs-outputs/gotchas and fixes weak ones.
  Header audit 2026-12-24: all 12 headers already in audit.sh/doctor.sh style (060 did the rewrite; 188 is the fresh full pass). Claims spot-checked: mouse-tune target path and hooks/pre-commit exist; tests/style.sh:55 runs modules-doc.sh --check; ui-shot.sh gamescope claims match stamped docs/agents/tool-docs/gamescope.md (lavapipe, udmabuf, zxdg_output gap). Candidate edits: dns-check.sh header lacks the fail-closed rule (only in --help).
  Subagent inline audit: 3 hits, none header-affecting. Fixed: diagnose-picker.sh stale ALL comment (ALL dead since 9ca2e37, no reader — removed comment + dead assignment); modules-doc.sh read_conf comment listed 4 of 5 fields (added optional); dns-check.sh header gained the fail-closed rule (verified lib/dns.sh:9,65,71). Out-of-scope bug found and split out: doctor.sh waybar staleness condition inverted -> .tasks/todo/205-doctor-waybar-reload-condition.md. Verified clean: install-spicetify arm64/pin claims, ui-shot vs tool-docs stamps, audit.sh lookbehind, sync.sh claims.
  code-review (both axes): no hard violations; the one shared note is the dead ALL=0 removal in diagnose-picker.sh — kept: the stale comment existed to justify it, no reader anywhere, autonomous-mode decision recorded per AGENTS.md.
