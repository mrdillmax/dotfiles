# recorder: full investigation — monitor mode, desktop mode, audio, colour

---
date: 2026-11-29
commit: `419eeb7`
files: `modules/recorder/home/.local/bin/record.sh`, `tests/record.sh`
check:
  1. Monitor mode — no "command not found" error, rofi menu shows monitor names
  2. Desktop mode — recording creates an output file (no silent failure)
  3. Grey colour — recordings have correct colours (not washed out)
  4. Region mode — still works as before
notes: Audio "both" (combined sink) was NOT changed — verify manually that
  mic+system audio records correctly. VAAPI users: use
  `-p color_range=full` with h264_vaapi/hevc_vaapi for correct colours.
