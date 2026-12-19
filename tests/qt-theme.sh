#!/usr/bin/env bash
# Qt platform theme routing: the session QT_QPA_PLATFORMTHEME value exported by
# modules/uwsm/env.common must theme Qt5 apps through the qt5ct plugin (qt5ct
# 1.8 and qt6ct each register both theme keys "qt5ct" and "qt6ct") and must
# leave Qt6 apps on libqt6ct.so.
#
# Unlike most tests this one launches the real Qt stack offscreen against a
# temporary HOME/XDG tree (no live config, no session): the mechanism under
# test lives in the installed plugins and cannot be stubbed. The live probes
# skip (pass) when PyQt5, the qt5ct plugin or qt6ct is missing.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }
finish() {
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    ((FAIL == 0))
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --- repo wiring: the session must export the theme variable ---
session_theme="$(sed -nE 's/^export QT_QPA_PLATFORMTHEME=(.*)$/\1/p' \
    "$ROOT/modules/uwsm/env.common" | tail -1 | tr -d '"')"
if [[ -z $session_theme ]]; then
    fail "modules/uwsm/env.common does not export QT_QPA_PLATFORMTHEME"
    finish
    exit $?
fi

# --- guards: skip the live probes when the Qt stack is absent ---
if ! command -v python3 >/dev/null 2>&1 ||
        ! python3 -c 'import PyQt5.QtWidgets' >/dev/null 2>&1; then
    pass "skip: python3 with PyQt5 not available"
    finish
    exit $?
fi
plugin_dir="$(python3 -c \
    'from PyQt5.QtCore import QLibraryInfo; print(QLibraryInfo.location(QLibraryInfo.PluginsPath))' \
    2>/dev/null)"
if [[ ! -e $plugin_dir/platformthemes/libqt5ct.so ]]; then
    pass "skip: qt5ct platform theme plugin not installed"
    finish
    exit $?
fi

# --- temporary tree: real template rendered to distinctive colors ---
test_color="#123456"
mkdir -p "$work/.config/qt5ct"
sed -E "s/\{\{colors\.[a-z_]+\.default\.hex\}\}/$test_color/g" \
    "$ROOT/modules/matugen/.config/matugen/templates/kde_scheme.colors" \
    >"$work/Matugen-test.colors"
if grep -q '{{' "$work/Matugen-test.colors" ||
        ! grep -q "$test_color" "$work/Matugen-test.colors"; then
    fail "kde_scheme.colors template did not render to test colors"
    finish
    exit $?
fi
printf '[Appearance]\ncustom_palette=true\ncolor_scheme_path=%s\nstyle=Fusion\n' \
    "$work/Matugen-test.colors" >"$work/.config/qt5ct/qt5ct.conf"

# --- Qt5: the session value must resolve the qt5ct plugin, apply its style
# (the qt5ct-style proxy wraps the configured Fusion style) and the scheme ---
# XDG_CONFIG_HOME is load-bearing, not redundant: with HOME alone the probe
# never reads the temp qt5ct.conf (default palette) — keep both pins.
qt5_probe="$(env HOME="$work" XDG_CONFIG_HOME="$work/.config" \
    QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME="$session_theme" \
    timeout 30 python3 - <<'PY'
import sys
from PyQt5.QtWidgets import QApplication
from PyQt5.QtCore import QTimer
app = QApplication(sys.argv)
def report():
    print(app.style().objectName())
    print(app.palette().window().color().name())
    app.quit()
# qt5ct applies the palette through a QueuedConnection call: spin the loop.
QTimer.singleShot(700, report)
app.exec()
PY
)"
mapfile -t qt5_lines <<<"$qt5_probe"
if [[ ${qt5_lines[0]:-} == "qt5ct-style" &&
        ${qt5_lines[1]:-} == "$test_color" ]]; then
    pass "Qt5 launch with session theme '$session_theme' applies qt5ct style + scheme"
else
    fail "Qt5 launch did not apply qt5ct: got style '${qt5_lines[0]:-<none>}', palette '${qt5_lines[1]:-<none>}' (expected qt5ct-style, $test_color)"
fi

# --- Qt6: the session value must keep Qt6 apps on their own plugin ---
if command -v qt6ct >/dev/null 2>&1; then
    env HOME="$work" XDG_CONFIG_HOME="$work/.config" \
        QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME="$session_theme" \
        qt6ct >/dev/null 2>&1 &
    q6_pid=$!
    q6_maps=""
    for _ in $(seq 1 20); do
        q6_maps="$(cat /proc/$q6_pid/maps 2>/dev/null || true)"
        [[ $q6_maps == *libqt6ct.so* || $q6_maps == *platformthemes* ]] && break
        sleep 0.5
    done
    if [[ $q6_maps == *"/platformthemes/libqt6ct.so"* ]]; then
        pass "Qt6 launch with session theme '$session_theme' loads libqt6ct.so"
    elif [[ -z $q6_maps ]]; then
        fail "qt6ct exited before the plugin check"
    else
        fail "Qt6 launch did not load libqt6ct.so under '$session_theme'"
    fi
    kill "$q6_pid" 2>/dev/null
    sleep 0.5
    kill -9 "$q6_pid" 2>/dev/null
    wait "$q6_pid" 2>/dev/null
else
    pass "skip: qt6ct not installed"
fi

finish
