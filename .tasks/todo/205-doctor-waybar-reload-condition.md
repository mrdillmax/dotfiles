# doctor: waybar reload check fires inverted

The Waybar staleness check in `scripts/doctor.sh` warns "Waybar started
before its config changed" under the condition that actually means waybar
started *after* the change: `elapsed < $(date +%s) - modified` compares the
process uptime (`ps -o etimes`) with the seconds since the config mtime
(`stat -c %Y`), so the warn fires exactly when no reload is needed and stays
silent when one is. Found by the 188 comment audit; verified against the
code, not a live run.

- [ ] Flip the comparison so the warn fires when waybar started before the
      config mtime; confirm both directions with the two commands' semantics
- [ ] Cover both directions with a test (stale waybar warns, fresh does not);
      pick the home per tests/AGENTS.md — doctor is read-only, so a stubbed
      unit test is the likely fit
- [ ] `make lint` + matching tests pass
