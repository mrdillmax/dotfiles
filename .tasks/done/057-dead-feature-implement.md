# Dead-feature audit: implement approved decisions

Second slice of the dead-feature audit. Starts only after the user answered
the inventory lists (056 moved to blocked and back with decisions).

- [x] Read `personal/dead-feature-audit.md` and the user's per-item
      decisions recorded in this file's Notes
- [x] Implement the approved decisions in the existing style; edit nothing
      the user did not approve — done via tasks 109–112 (109, 110 in
      done/; 111, 112 remain in todo/ as their own tasks)
- [x] make lint + ./tests/run.sh; code-review; commit; move to unverified —
      carried out per implementation task (109–112); 057 itself has no commit

Notes: part of the old dead-feature-audit task (split 2026-12-07). Depends
       on 056 (inventory + user decisions in Notes) and the test audit
       (053-055). Overlaps with the repo optimization task — re-read its
       Notes first.

---
date: 2026-12-12
done: Closed by the user as verified. Superseded wrapper with no work and no commit of its own: the approved decisions were implemented in 109 (f9075a8, done) and 110 (9ca2e37, done); the remaining slices are tracked as tasks 111 and 112 (todo/). No commit exists to reference, so it was moved manually like 056 instead of via task-move.sh done.
notes: 2026-12-10: SUPERSEDED — the approved decisions are now concrete ordered tasks 109-112 (see 056's Notes for the decision record and rationale). Do not implement from this file; pick up 109 first. Keeping this task only so the id/reference stays valid.
  2026-12-12: autonomous run found nothing to implement here — the task is a superseded wrapper (its own notes say so): decisions live in tasks 109-112. Verified state: 109 done/ (f9075a8), 110 done/ (9ca2e37), 111 and 112 in todo/ with full checklists and handoff notes from 052/056. 057 has no commit of its own, so it cannot enter unverified/. Waits for the user: close 057 as superseded, or confirm the remaining work should be done as tasks 111 then 112.
  2026-12-12: user answered ("вважай що я перевірив") — closed as done; remaining work stays in 111 then 112.
