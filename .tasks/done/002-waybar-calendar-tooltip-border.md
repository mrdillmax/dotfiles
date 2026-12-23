# Waybar calendar tooltip: fix the offset GTK3 window border

The calendar tooltip shows a thin border that sits far from the content; the
same offset border also shows on Qalculate! (GTK3, CSD) — user screenshots.

Revised goal (user, 2026-12-08, after the removal plan): do NOT remove the
border — keep an accent border on the waybar tooltip and on Qalculate, but
drawn cleanly on the window edge (like the Hyprland window border), not
offset into the shadow margin.

Root cause (verified against GTK3 source and the adw-gtk3 theme):

- The GTK3 tooltip window is `GtkTooltipWindow`: CSS node `tooltip`, classes
  `background` + `csd` (gtktooltipwindow.c calls `_gtk_window_request_csd`),
  and every GtkWindow has a `decoration` subnode (gtkwindow.c docs).
- `modules/theming/home/.config/gtk-3.0/gtk.css` (commit 81b4378, intended for
  portals/dialogs) sets a bare `decoration { border: 1px solid
  alpha(@accent_color, 0.28); }` — the selector matches EVERY GTK3 window's
  decoration node, including the waybar tooltip and Qalculate.
- adw-gtk3 gives `decoration` a `margin: 10px` (shadow area), so that border is
  drawn ~10px away from the visible window content — the offset frame.
- The waybar style.css reset (`tooltip, tooltip > box, tooltip > box > label`)
  never covered the `decoration` node, so the border survived. The earlier
  Hyprland window rule (12ee90f) targeted the wrong layer; reverted (eef30c1).
- The original subtask approach (`-gtk-outline-color`, `viewport` selectors)
  was wrong: the GTK3 tooltip tree is `tooltip > box > {image,label,custom}`;
  there is no viewport node.

Plan (user-approved 2026-12-08, revised to keep-a-clean-border):

- [x] Replace the bare `decoration { border }` rule in
      modules/theming/home/.config/gtk-3.0/gtk.css with
      `window.csd, dialog.csd { border-radius: 12px; border: 2px solid
      alpha(@accent_color, 0.28); }` — the window node frame is drawn at the
      content edge, so the border hugs the window instead of sitting in the
      shadow margin.
- [x] Add a `tooltip` rule in waybar style.css (2px
      `alpha(@primary_fixed_dim, 0.28)`, radius 12px) after the reset block;
      the tooltip node is named `tooltip`, so the gtk.css `window.csd` rule
      cannot reach it.
- [x] Run `make lint` and the matching tests (lint ok; configs+style 122/122).
- [ ] User verifies live: no offset border on the calendar tooltip and on
      Qalculate; CSD dialogs keep 12px rounding.

---
date: 2026-12-08
commit: `d8179b2`
files: `modules/theming/home/.config/gtk-3.0/gtk.css modules/waybar/home/.config/waybar/style.css`
check: After ./install.sh: the calendar tooltip and Qalculate show a clean 2px accent border at the window edge (no offset frame in the shadow margin); on Qalculate the ring's top edge runs just under the titlebar; CSD dialogs keep 12px rounding.
done: User verified live after install.sh: calendar tooltip and Qalculate show a clean 2px accent border at the window edge, no offset frame in the shadow margin, CSD dialogs keep 12px rounding. Fix moved the border from the decoration node (drawn inside the 10px shadow margin) to window.csd/dialog.csd (drawn at the content edge per gtk_window_draw) and added a matching tooltip rule in waybar's stylesheet.
notes: 2026-12-08 diagnosis (verified vs GTK3 source + adw-gtk3 theme): root cause is the bare decoration border rule in modules/theming/home/.config/gtk-3.0/gtk.css (81b4378) — matches every GTK3 window decoration node; tooltip window is node tooltip with classes background+csd (gtktooltipwindow.c), decoration carries theme margin 10px, so the border renders ~10px off content. Same artifact on Qalculate (GTK3 CSD, floating rule). User decisions: remove the decoration rule fully (keep window.csd/dialog.csd rounding); extend task scope to both manifestations. Old subtask (-gtk-outline-color, viewport) was wrong. Waybar reset never covered decoration; Hyprland rule 12ee90f was wrong layer, reverted eef30c1.
  REVISED 2026-12-08 (user): do not remove the border — keep an accent border on the waybar tooltip and Qalculate, but aligned to the window edge (like the Hyprland window border), not offset into the shadow margin. Technical note (gtkwindow.c gtk_window_draw + get_shadow_width): decoration border is drawn on the decoration border-box, which sits inside the shadow/margin area (adw-gtk3 decoration margin 10px) — that is the offset artifact; the window node frame is drawn at the content edge. Candidate fixes: border on window.csd node, or decoration border with margin reset for popups. Verify empirically with headless GTK before committing.
  DECIDED 2026-12-08: border on `window.csd`/`dialog.csd` (not decoration). A decoration-node border would be drawn at inset window_border − border ≈ 8px inside the shadow margin — still offset; rejected. Style confirmed by user: 2px, alpha(@accent_color, 0.28), radius 12px.
  DECIDED 2026-12-08: waybar tooltip gets its own `tooltip` rule in waybar style.css. GtkTooltipWindow's CSS node name is `tooltip` (not `window`), so `window.csd` cannot match it; waybar's provider is the right place since the tooltip look already lives there. Uses @primary_fixed_dim (= @accent_color in gtk.css) from the generated colors.css.
  VERIFIED 2026-12-08 (live GTK3 probe on the user's Wayland session, window's own buffer via gdk_pixbuf_get_from_window + programmatic pixel analysis, captures deleted): with the new gtk.css the 2px accent ring (76,88,108) sits flush at the buffer edges — left x=0,1, right x=944,945, bottom y=1020,1021 — and on top starts at y=47, exactly at the content-area top below the titlebar (gtk_window_draw draws the window node frame at window_border.top + title_height). No offset into the shadow margin. Headless Hyprland is not usable in the sandbox (no /dev/dri, aborts), so the probe ran against the live compositor with a 10s window; full-screen captures were analyzed programmatically only and deleted.
  REVIEW 2026-12-08 (code-review skill, diff vs 4303a84): Standards — no hard violations; duplicated 2px accent value across the two stylesheets is unavoidable (separate providers, no shared file) and cross-referenced in comments. Spec — implementation matches; fixed a stale reset-block comment in waybar style.css (the "double frame" rationale predates the decoration-border removal; reworded to the theme-override rationale) and made the gtk.css comment precise about the top edge sitting under the titlebar. Known nuance for user verification: on CSD windows with a titlebar (Qalculate) the accent ring's top edge runs just under the titlebar, not around it — inherent to gtk_window_draw, no clean selector alternative (a decoration-node border is offset into the shadow margin, which was the original bug).
