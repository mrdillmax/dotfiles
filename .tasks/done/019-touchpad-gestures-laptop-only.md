# Touchpad: migrate gestures to laptop only, add 5 new gestures

---
date: 2026-12-07
commit: `d1497e6`
files: `hosts/desktop/input.lua hosts/laptop/input.lua tests/configs.sh tests/lua-binds.sh`
check:
  1. 3-finger horizontal swipe still switches workspaces
  2. 4-finger horizontal swipe still moves window between workspaces
  3. 2-finger pinch in/out zooms cursor area (cursor_zoom, live mode)
  4. 3-finger down closes active window
  5. 4-finger down toggles fullscreen (maximized)
  6. 4-finger up opens terminal (kitty)
  7. 4-finger tap opens rofi (app launcher)
  8. Desktop host: no gesture blocks in input.lua (no touchpad)
done: Verified live: workspace swipes, pinch zoom, 3-finger down, 4-finger down, desktop host all pass; 4-finger up and 4-finger tap broken, split into task 066.
notes: Pinch-to-zoom uses cursor_zoom live mode — zooms area around cursor.
  4-finger tap may conflict with 4-finger swipe if trackpad reports tap
  as a separate event during swipe. Test both gestures independently.
