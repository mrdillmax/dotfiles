# Evaluate hyprKCS as a replacement for custom keybinds

---
date: 2026-12-05
commit: `none (evaluation-only)`
files: `modules/hypr/home/.config/hypr/hyprland.lua, modules/binds-cheatsheet/`
done: hyprKCS (master 6319243) parses only textual hyprland.conf (bind/source/submap/$var lines, *.conf sources); zero Lua support in src. This repo uses hyprland.lua with dynamic binds and no hyprland.conf exists, so migration is impossible; binds-cheatsheet.sh already covers the viewer use-cases. User confirmed; possible follow-up: dotfiles-style binds tool or upstream Lua PR.
