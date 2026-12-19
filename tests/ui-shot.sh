#!/usr/bin/env bash
# Tests for scripts/ui-shot.sh (the headless visual self-check harness).
#
# Three cases, each skipping green when its prerequisites are missing (the
# device/file guards mirror the harness and tests/gamescope-render.sh):
# - dead session: a stub gamescope that exits at once (logging its
#   invocation) must make the harness fail — rc 1, a FAIL line on stderr,
#   no SHOT line.
# - lying capture: a real session with a stub gamescopectl (logging its
#   invocation) that exits 0 without writing anything must make the harness
#   fail — it verifies the shot file, not just the capture exit code.
# - live session: real gamescope + es2gears_wayland with a fixture .rasi
#   tree must produce a SHOT line naming a non-empty PNG with PNG magic
#   bytes, plus the generated colors.rasi stub in the staged tree.
#
# Both stub cases are non-vacuous by construction: had the stub not fired,
# the real tools would have produced a shot and the harness would exit 0.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UI_SHOT="$ROOT/scripts/ui-shot.sh"
EGL_MESA=/usr/share/glvnd/egl_vendor.d/50_mesa.json
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
# shellcheck disable=SC2329 # invoked by the EXIT trap below
cleanup() { rm -rf "$work"; }
trap cleanup EXIT

# --- prerequisites -------------------------------------------------------------------

shopt -s nullglob
icd=(/usr/share/vulkan/icd.d/lvp_icd*.json)
shopt -u nullglob
devices_ok=1
((${#icd[@]})) || devices_ok=0
[[ -f $EGL_MESA ]] || devices_ok=0
[[ -w /dev/udmabuf ]] || devices_ok=0

missing=""
for tool in gamescope es2gears_wayland gamescopectl; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done

# --- dead session: the harness must fail, not report a shot ---------------------------

if ((devices_ok)) && command -v gamescopectl >/dev/null 2>&1; then
    dead_bin="$work/dead-bin"
    mkdir -p "$dead_bin"
    # The stub logs its invocation so the case proves the stub fired.
    printf '#!/bin/sh\necho fired >>%s\nexit 1\n' "$work/dead.log" >"$dead_bin/gamescope"
    chmod +x "$dead_bin/gamescope"
    out="$(PATH="$dead_bin:$PATH" bash "$UI_SHOT" - -- true 2>"$work/dead.err")"
    rc=$?
    if ((rc != 0)) && grep -q '^FAIL ' "$work/dead.err" && [[ $out != *SHOT* ]] \
        && [[ -s $work/dead.log ]]; then
        pass "dead session: the stub gamescope fired and the harness fails without a shot (rc=$rc)"
    else
        fail "dead session: expected a fired stub, a FAIL and no SHOT (rc=$rc, out: $out, err: $(tail -n 2 "$work/dead.err"))"
    fi
else
    pass "dead session skipped (no lvp ICD / mesa vendor / writable /dev/udmabuf, or no gamescopectl)"
fi

# --- lying capture: gamescopectl exiting 0 without a file must fail ---------------------

if ((devices_ok)) && [[ -z $missing ]]; then
    lie_bin="$work/lie-bin"
    mkdir -p "$lie_bin"
    printf '#!/bin/sh\necho fired >>%s\nexit 0\n' "$work/lie.log" >"$lie_bin/gamescopectl"
    chmod +x "$lie_bin/gamescopectl"
    out="$(PATH="$lie_bin:$PATH" bash "$UI_SHOT" --settle 1 - -- es2gears_wayland 2>"$work/lie.err")"
    rc=$?
    if ((rc != 0)) && grep -q '^FAIL ' "$work/lie.err" && [[ $out != *SHOT* ]] \
        && [[ -s $work/lie.log ]]; then
        pass "lying capture: the stub gamescopectl fired and the harness fails when it writes no file"
    else
        fail "lying capture: expected a fired stub, a FAIL and no SHOT (rc=$rc, out: $out, err: $(tail -n 2 "$work/lie.err"))"
    fi
else
    pass "lying capture skipped (missing:$missing or no headless devices)"
fi

# --- live session: a real shot from a staged config tree -------------------------------

if ((devices_ok)) && [[ -z $missing ]]; then
    cfg="$work/cfg/theme"
    mkdir -p "$cfg"
    cat >"$cfg/config.rasi" <<'EOF'
@import "colors.rasi"

* {
    background-color: @bg;
    font: "monospace 10";
}
EOF
    out="$(bash "$UI_SHOT" --settle 1 "$cfg" -- es2gears_wayland 2>"$work/live.err")"
    rc=$?
    shot=""
    if [[ $out =~ SHOT\ (.+) ]]; then
        shot="${BASH_REMATCH[1]}"
    fi
    if ((rc != 0)) || [[ -z $shot ]]; then
        fail "live session: expected rc 0 and a SHOT line (rc=$rc, err: $(tail -n 2 "$work/live.err"))"
    else
        magic="$(head -c 8 "$shot" | od -An -tx1 | tr -d ' \n')"
        # The private HOME layout is harness-internal; assert the palette
        # stub for the staged theme tree exists anywhere under the work dir.
        staged="$(find "$(dirname "$shot")" -name colors.rasi -path '*theme*' 2>/dev/null | head -n1)"
        if [[ $magic == "89504e470d0a1a0a" ]] && [[ -s $shot ]] \
            && grep -q '^    bg:' "$staged" 2>/dev/null; then
            pass "live session: PNG shot ($shot) plus the staged palette stub"
        else
            fail "live session: bad magic ($magic), empty shot, or missing stub ($staged)"
        fi
    fi
else
    pass "live session skipped (missing:$missing or no headless devices)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
