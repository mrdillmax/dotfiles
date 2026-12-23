# Optimization: share the brightness percent helpers inside the hypr module

Cluster D of the 058 dedup split (personal/repo-optimization-inventory.md
§C). The inventory claimed ddc-display.sh and panel-brightness.sh (both in
modules/hypr/home/.local/bin/) duplicate get_percent/set_percent; verified
2026-12-16 that they share names only (see notes) — the 058 keep-rule
applies instead of the extraction. Same module, so a module-local shared
file would have been enough had real duplication existed.

- [x] Test baseline first (058 scope rule): tests/ddc-display.sh covers
      ddc-display.sh and is green before the refactor (9 passed);
      panel-brightness.sh had NO dedicated test — added the stub-based
      tests/panel-brightness.sh first and confirmed it green (12 passed,
      mutation-checked) before touching the scripts
- [x] Extract get_percent/set_percent into a module-local file sourced by
      both scripts — superseded: the functions are not duplicates (ddc:
      VCP primitives; panel: backend dispatcher that delegates DDC to
      ddc-display.sh), so there is nothing to extract; no shared file
- [x] Behavior must not change for either script (same output, same exit
      codes); keep-rule verdict recorded in notes: keep both copies —
      merging the only real residue (MIN/MAX bounds + clamp, ~7 lines)
      would add the first module-local sourced library under
      ~/.local/bin for no gain
- [x] Tests green after the refactor (no refactor landed: 13 passed in
      tests/panel-brightness.sh, mutation-checked); make lint; code-review
      (Standards+Spec, findings applied); commit; move to unverified

Notes: split from 058 on 2026-12-12 after the user confirmed the scope.
Independent of 127/128/129 — this cluster needs no shared-mechanism
decision. If the panel-brightness test reveals the script is otherwise
untested, the new test stays regardless of the refactor (it closes part
of the 055 legacy-gap list).

---
date: 2026-12-18
commit: `6c731c8`
files: `tests/panel-brightness.sh`
check: 1. ./tests/run.sh panel-brightness passes on the host (13 checks; the test stubs its own PATH, so it passes with or without brightnessctl installed).
    2. Nothing live to verify in the scripts themselves: the task landed test-only after the keep-rule verdict (the two get_percent/set_percent are not duplicates — see notes); brightness behaviour is unchanged.
done: Landed tests/panel-brightness.sh (13 checks: backend priority, clamp 5/100 on both paths, dim/restore state per path, device-less brightnessctl fallthrough, no-backend rc=1, usage rc=2); mutation-checked. Dedup premise verified false (get_percent/set_percent are name-matches only) -> keep-rule verdict, copies kept; inventory 058 C-4 corrected. User verified on host: ./tests/run.sh panel-brightness 13 passed, no live behaviour change.
notes: Premise checked false 2026-12-16: the two get_percent/set_percent share names only. ddc-display.sh:128-149 are DDC/CI VCP primitives (read_vcp + to_percent/to_raw over target displays); panel-brightness.sh:45-65 is a backend dispatcher that delegates DDC to ddc-display.sh via PATH. Git: unchanged since the 058 inventory except 8f8ea80 (--cached); inventory C-4 is a name-match false positive.
  Real residual duplication between the two scripts: MIN_PERCENT=5/MAX_PERCENT=100 plus clamp semantics (ddc-display.sh adjust_percent inline, panel-brightness.sh clamp(), and brightness-adjust.sh:40-41 hardcodes the same bounds). Keep-rule verdict: keep the copies — extracting ~7 stable lines would create the first module-local sourced library under ~/.local/bin (no repo precedent; inventory C-2 calls bin-script self-containment deliberate and defers the shared-prelude mechanism to task 129) and add a runtime file dependency to the brightness hot path. That is indirection for no gain.
  Added tests/panel-brightness.sh (12 checks: backend priority, clamp 5/100, dim/restore state on both paths, device-less brightnessctl fallthrough, no-backend failure, usage exit 2). Mutation check: replaced the MAX_PERCENT clamp with true -> red (FAIL 'set calls: ... set 150%'), restored from a copy, green again (12 passed). brightnessctl -m format verified against source (Hummer12007/brightnessctl master, print_device: id,class,curr,percent%,max) so the stub answers in the real format.
  Review fixes applied: dropped unused stub knobs (DDC_AVAIL_RC/DDC_PERCENT/BRIGHT_CURRENT/BRIGHT_MAX), XDG_STATE_HOME on the backend-less runs, added a DDC-path clamp case (set 150 -> set 10 100) so the header's clamp claim is proven on both paths; final newline added. Test now 13 checks; mutation re-run on the updated file: clamp line replaced -> red (internal set AND ddc clamp FAIL), restored -> green. Standards+Spec review: no other findings (duplicated rc/assert blocks kept — matches tests/brightness.sh and tests/idle.sh style).
