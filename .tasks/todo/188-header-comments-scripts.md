# Header comments: scripts/ (full pass)

Every `scripts/*.sh` gets a header comment in the existing `audit.sh` /
`doctor.sh` style: purpose, inputs/outputs, gotchas. Full pass over all
scripts, not only the weak ones.

- [ ] Header audit and rewrite for every file in `scripts/`
- [ ] Comments state rules inline; claims about external tools verified
  against the tools themselves (AGENTS.md external-options rule)
- [ ] `make lint` passes

---
notes: Blocked by: 185 (glossary vocabulary). Blocks: none. Split from a
  single comment task into scripts/ + lib/ per user decision 2026-12-23.
