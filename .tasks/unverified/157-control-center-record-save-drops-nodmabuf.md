# Control center: record_save drops a hand-set NO_DMABUF

record.sh reads NO_DMABUF from ~/.config/dotfiles/record.conf (modules/recorder/
home/.local/bin/record.sh:57, used at :255 to add --no-dmabuf), but nothing
writes it: the control center's record_page shows only capture mode, audio,
frame rate and output folder, and record_save rewrites the whole file from
those four values. A user who sets NO_DMABUF=1 by hand loses it the next time
they save any recording setting.

Decide: either show NO_DMABUF as a row on the Recording page (it is a debug
knob — confirm it deserves one), or make record_save preserve unknown keys
(read the file, keep lines whose key the page does not manage, write them
back). Keep record.sh's "written by the control center" ownership contract
either way.

Found by task 130's state-read inventory (kept in personal/done or unverified,
see 130's notes); not in 130's scope.

- [x] Decide the fix (row vs preserve-unknown-keys) and implement it in
      dotfiles-control-center
- [x] Test in tests/control-center.sh (stub pattern): the hand-set value
      survives a save, or the row flips it; mutation check per tests/AGENTS.md
- [x] make lint; code-review; commit; move to unverified

---
date: 2026-12-18
commit: `73b8ca3`
files: `modules/control-center/.local/bin/dotfiles-control-center modules/recorder/.local/bin/record.sh tests/control-center.sh`
check: 1. Add NO_DMABUF=1 to ~/.config/dotfiles/record.conf by hand (create the file if absent). 2. Open the control center, change any Recording setting (e.g. audio source). 3. Confirm NO_DMABUF=1 is still in record.conf and the next record.sh start passes --no-dmabuf (visible in $XDG_RUNTIME_DIR/dotfiles-record.d/log).
notes: Decision (2026-12-18, autonomous): preserve-unknown-keys in record_save, no NO_DMABUF row. Rationale: NO_DMABUF is a debug knob (wf-recorder --no-dmabuf for when dmabuf capture fails); a menu row would present it as a regular setting and clutter the Recording page. The bug is the silent drop, and keeping unmanaged lines fixes it generically for any hand-set key, now and later. Precedent: ws_write_preset keeps hand-written comments/arrays it does not manage. Ownership contract kept: record_save still fully owns MODE/AUDIO/FPS/OUTPUT (rewrites them every save); every other line is the user's and is kept verbatim after the managed keys. record.sh unchanged except its header comment documents the preservation.
  Implemented in dotfiles-control-center record_save: buffers every line whose key is not MODE/AUDIO/FPS/OUTPUT (kept verbatim after the four managed keys) and writes them back; record_config_values comment and record.sh header document the preservation. Tests added to tests/control-center.sh: fresh save writes exactly the four managed keys (no stray blank line), and a driven record_page (Audio -> Microphone, then cancel) rewrites AUDIO=mic while NO_DMABUF=1 and a comment line survive exactly once. Mutation check: replaced kept+=("$line") with ':' (keep nothing) -> bash -n OK, tests/control-center.sh went red (FAIL 'record_save dropped or duplicated a key', 103 passed/1 failed); restored from copy (cmp identical, trailing newline), rerun green 104 passed/0 failed. shellcheck -x clean on all three touched files.
  Baseline: make lint ok; ./tests/run.sh (via make check) test ok; doctor ok; make check audit FAILED on the PRE-EXISTING hit docs/agents/tool-docs/hypr-helpers.md:80 'allow_empty_password = false' (git-ignored local tooling, matches the password pattern; tasks 152/154 verified the same failure on a clean stash; unrelated to this diff, which touches only the three files in the commit).
  Code review (both axes, parallel read-only agents): Standards — no hard violations; soft note: the notify stub log was unasserted, fixed by asserting 'Recording audio: mic' (test now 105 passed/0 failed, make lint ok); mild key-list duplication across record_save/record_config_values judged acceptable (explicit-keys style, ws_write_preset precedent). Spec — approve: no missing requirements, no scope creep, no wrong implementation; verified red/green mutation independently; key matching exact (OUTPUTDIR kept), buffer-before-truncate correct, save-time freshness correct. Two non-blocking observations recorded: kept-line order unpinned (cosmetic), unreadable-conf truncation is pre-existing.
