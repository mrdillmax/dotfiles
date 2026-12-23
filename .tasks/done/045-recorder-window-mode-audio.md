# recorder: window mode replaces desktop mode, audio both fixed

---
date: 2026-11-29
commit: `de0da90`, `5877bca`
files: `modules/recorder/home/.local/bin/record.sh`, `modules/control-center/home/.local/bin/dotfiles-control-center`, `tests/record.sh`
done: replaced desktop mode (focused monitor, no real value) with window mode (parses `hyprctl activewindow` at/size, passes as `-g` region); Control Center menu updated to show Window; audio "both" now uses module-null-sink + two loopbacks (sink.monitor → null-sink for system, mic → null-sink for mic), all module IDs stored and unloaded in stop() to prevent feedback; 7/7 tests pass, 2 new tests added for window geometry
