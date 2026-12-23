# External dotfiles: analyze caelestia shell

Analyze caelestia-dots/shell (https://github.com/caelestia-dots/shell) as
part of the external-dotfiles chain (080 -> this -> 099). Research only; no
repo changes. "A fluid, morphing shell for your Linux desktop" (Quickshell,
13.8k) — the r/unixporn favorite and the UX reference for panels and
launchers.

- [x] Shallow-clone into /tmp/opencode; read the README, the install scripts
      and the shell layout first; treat every repo script as read-only input
      and run nothing (safe-borrowing checklist:
      personal/rice-research-insights.md sections C-D)
- [x] Map the stack: compositor config language and pinned version, bar,
      launcher, notifications, theming pipeline, installer/update/removal
      approach, package management
- [x] Extract ideas worth integrating into this repo (Arch + stow +
      Hyprland Lua + matugen + waybar/rofi/dunst + control-center):
      control-center/menu features, keybinds, installer behavior, package
      replacements, tool swaps, theming, scripts — small changes count; per
      idea: what it does + rough scope
- [x] Check each idea against the current repo (grep modules/, lib/,
      packages/catalog.tsv): already have / worth adopting / not a fit
      (with reason)
- [x] This repo keeps waybar/rofi/dunst (079 section C): extract UX and
      interaction patterns, not a migration; also check the companion repo
      caelestia-dots/caelestia (4.9k)
- [x] Write the findings to personal/external-dotfiles/caelestia-shell.md;
      record dead ends and too-large material there too

---
date: 2026-12-20
commit: `none`
files: `none`
check: Read personal/external-dotfiles/caelestia-shell.md; spot-check cited caelestia paths against fresh clones (/tmp/opencode/{caelestia-shell,caelestia,caelestia-cli} are ephemeral: git clone --depth 1 https://github.com/caelestia-dots/{shell,caelestia,cli}); confirm 'already have' verdicts still match modules/, lib/, packages/catalog.tsv — especially: hypridle.conf.in has no inhibitor block, battery-alert.sh has no critical action, make lint has no Lua gate, and the PiP 'not a fit' rests on tool-docs SEGV #16291 (hyprland.md:575-578).
notes: depends on 080 (inventory personal/external-dotfiles-inventory.md);
  chain 080 -> 086-098 -> 099; findings feed 099; read
  personal/rice-research-insights.md section E first so confirmed items are
  not re-proposed.
  Cloned /tmp/opencode/{caelestia-shell,caelestia,caelestia-cli} (shell head 39fab9b 2026-12-17; dots 0cbe0a1 2026-12-14). Digest-1 (shell repo, ses_d6e9d7d66ffe71wgFvy04okMI7): Quickshell shell replaces waybar/rofi/dunst/hyprlock/swayosd/swww; own freedesktop notification daemon (Notifs.qml NotificationServer, disk-persisted history, DND gates popups only); lock = WlSessionLock+PamContext (fprintd, howdy/visage face auth); nexus = in-shell settings app with page registry; GameMode daemon strips animations/blur/rounding/gaps via 'eval hl.config({...})' runtime IPC, restore = hyprland reload; idle = Quickshell IdleInhibitor/IdleMonitor replaces hypridle (lock/dpms/suspendThenHibernate, inhibit when audio/charging); BatteryMonitor warnLevels toasts + critical->hibernate; Bar wheel = workspaces/volume(top)/brightness(bottom); launcher prefix grammar '>' actions + '@field' scoped app search + inline calc/scheme/variant/wallpaper; apps.sqlite launch-frequency ranking; areapicker -> swappy; Recorder = gpu-screen-recorder state machine; VPN adapters wireguard/warp/netbird/tailscale; lyrics tap-to-seek; cava/aubio visualisers; NO matugen (zero hits) - M3 palette from scheme.json written by CLI; shell renders wallpaper itself (Background layer + ~28 GLSL transition shaders); scripts/trs.fish = i18n xgettext pipeline (NOT speech-to-text); CMake installs QML to /etc/xdg/quickshell + patches watchFiles true->false; quickshell-git required per README, unenforced in code. Digest-2 (dots+cli subagent ses_d6e8fe818ffePkO23kY7utcggV, report in conversation); key: hypr Lua config, no version pin, user-override seam hypr-vars.lua/hypr-user.lua never touched by updates; manifest.toml ~26 components (18 default-on) + per-component packages/entries(src->dest glob)/post_install/post_update/post_package hooks; CLI = Python ~2k LOC (pillow + materialyoucolor only), paru/yay, copy-based deploy with 3-way diff -> .new conflict files, state journal dots-state.json, NO uninstall/doctor; scheme pipeline = materialyoucolor M3 + custom Celebi hue scoring, smart variant/mode from wallpaper thumbnail, fan-out to ~15 apps via templates + OSC 10/11/12 writes to /dev/pts + sudo -n /etc chromium policies (aggressive, don't copy); wallpaper cmd writes path.txt+thumbnail symlinks, postHook, does NOT set wallpaper itself; hyprland pickup via scheme/current.lua written by CLI, no hyprctl reload; .luarc.json/.luacheckrc lint config in dots repo.
  DONE 2026-12-20. Deliverable: personal/external-dotfiles/caelestia-shell.md (snapshot, stack map vs this repo, 4 adopt ideas, ~20 already-have verdicts, ~18 not-a-fit with reasons, ecosystem input for 099, dead ends). Adopt candidates for 099: (1) hypridle audio-playback inhibitor (small, verified gap); (2) critical-battery suspend/hibernate action in battery-alert.sh (small, optional, laptop-only); (3) dunstify toasts on silent gamemode/DND toggles (small, optional); (4) luac -p Lua syntax gate in make lint (small, optional). Notable rejections: PiP bind blocked by documented SEGV #16291 (float+pin crash path, tool-docs hyprland.md:575-578); launcher prefix grammar / frequency ranking not fit for rofi; copy-deploy .new conflicts / manifest prompting / materialyoucolor-swap / OSC-pty / sudo -n /etc / VPN / weather / fprint all not-a-fit with reasons. Ecosystem input: E#4 premise refined (dunst-history.sh already gives history viewing; real gap = persistence+grouping, caelestia Notifs persistence + grouped sidebar show the full shape); second confirmation of 086 'every action is a CLI'; risk evidence for task 102 (no version pins, no tests, no uninstall/doctor in caelestia stack). Empty diff (personal/ only) -> review agents skipped per AGENTS.md; findings verified against cited repo files (digests ses_d6e9d7d66ffe71wgFvy04okMI7 shell, ses_d6e8fe818 dots+cli) + this repo's modules/, lib/, catalog, tool-docs greps. make lint green (no repo changes).
