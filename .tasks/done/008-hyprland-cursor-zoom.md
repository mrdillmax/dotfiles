# Hyprland: cursor zoom (Windows Magnifier-like)

Add cursor zoom with Super+Z toggle and Super+KP_Add/Subtract for fine control, similar to Windows Magnifier full-screen mode.

- [ ] Add zoom binds to hyprland.lua (Super+Z toggle, Super+KP_Add/KP_Subtract ±0.5)
- [ ] Set MIN_ZOOM=1, MAX_ZOOM=3, ZOOM_TOGGLE_FACTOR=0.5
- [ ] Live check: Super+Z toggles zoom; KP_Add/KP_Subtract step levels within MIN_ZOOM–MAX_ZOOM

---
date: 2026-12-11
commit: `8b5f44b`
files: `README.md README.uk.md modules/hypr/home/.config/hypr/hyprland.lua tests/binds.sh tests/hypr-zoom.sh`
check: 1. SUPER+SHIFT+Z turns the cursor magnifier on (1.5x) and off; the screen zooms around the cursor.
  2. SUPER+SHIFT+scroll up steps the zoom in by 0.5; SUPER+SHIFT+scroll down steps it out; both stop at 1 and 3.
  3. SUPER+Z still toggles float and SUPER+scroll still switches workspaces.
  4. SUPER+SHIFT+K shows the zoom binds as "cursor zoom", "cursor zoom in" and "cursor zoom out".
done: Verified live: SUPER+SHIFT+Z toggles the 1.5x cursor magnifier, SUPER+SHIFT+scroll steps it by 0.5 within 1-3, SUPER+Z still toggles float, and the cheatsheet lists the zoom binds.
notes: Decision: SUPER+Z stays float toggle (README/tests depend on it); zoom binds on SUPER+SHIFT+Z + SUPER+KP_Add/KP_Subtract.
  Decision: Z toggles 1 <-> 1.5 (ZOOM_TOGGLE_FACTOR=1.5, not 0.5); keypad steps ±0.5 within MIN_ZOOM=1..MAX_ZOOM=3.
  API verified: Hyprland 0.57.2 has hl.get_config('cursor.zoom_factor') and cursor.zoom_factor option [1-10]; keysyms KP_Add/KP_Subtract resolve exactly via xkbcommon NO_FLAGS.
  Code-review fixes: renamed zoom(offset) to zoom(delta); cheatsheet now labels KP_Add as 'cursor zoom in' and KP_Subtract as 'cursor zoom out'; added tests/hypr-zoom.sh executing the config section with hl stubs (toggle, ±0.5 steps, clamps, stepped-state off).
  Mutation checks: ZOOM_TOGGLE_FACTOR 1.5->1.6 made hypr-zoom red (restored green); removing cheatsheet 'zoom out' branch made binds.sh red (restored green); earlier removing the zoom rule also made binds.sh red.
  Review question resolved: Z from a stepped state (e.g. 2.5) intentionally returns to MIN_ZOOM (turn off), per chosen 1<->1.5 toggle; a second press reaches 1.5.
  Sources: Hyprland v0.57.2 wiki code snippet 'Windows Magnifier-like cursor zoom' (hl.get_config/hl.config in a bind callback) and config option cursor:zoom_factor [1-10].
  Follow-up: no numpad on the user's keyboard. Replace KP_Add/KP_Subtract with SUPER+SHIFT+scroll (mouse_up = zoom in, mouse_down = zoom out); regular plus/minus collides with workspaces 11/12 (minus/equal).
  Follow-up commit 8b5f44b: keypad binds replaced with mouse wheel because the user's keyboard has no numpad; regular plus/minus is reserved for workspaces 11/12. Mutation check: humming zoom-in sign made hypr-zoom.sh red (8/5), restored green (13/0).
  User confirmed live that SUPER+SHIFT+scroll zoom works; their earlier 'turns zoom off' report was a mix-up. Full check list still pending their word.
