#!/usr/bin/env bash
# Headless Hyprland smoke test: starts the real Hyprland against the repo's
# config on a render node, asserts it comes up, answers hyprctl, and evaluates
# the config's Lua without errors, then tears it down. Skips when no usable
# render node exists (the sandbox without the ai-box device grant).
#
# The live session stays out of reach: Hyprland runs under its own
# XDG_RUNTIME_DIR and a private config tree, and env -i keeps the host
# WAYLAND_DISPLAY / HYPRLAND_INSTANCE_SIGNATURE away from it, so the nested
# Wayland backend finds no socket to connect to. Once a usable node is
# detected every failure is a FAIL — the test never downgrades to a skip after
# the compositor was expected to start (fail closed).
#
# HYPR_SMOKE_DRM_DIR overrides the DRM directory scanned for render nodes
# (default /dev/dri); mutation checks point it at a fake node to exercise the
# fail-closed path without a device grant.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR_CONF="$ROOT/modules/hypr/.config/hypr"
DRM_DIR="${HYPR_SMOKE_DRM_DIR:-/dev/dri}"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
HYPR_PID=""

# shellcheck disable=SC2329 # invoked by the EXIT trap below
cleanup() {
    if [[ -n $HYPR_PID ]]; then
        kill -KILL "$HYPR_PID" 2>/dev/null
    fi
    rm -rf "$work"
}
trap cleanup EXIT

finish() {
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    ((FAIL == 0))
}

# True while the compositor child is actually running: a zombie still answers
# kill -0, so also check the process state (Z = exited, not reaped yet).
pid_alive() {
    local pid="$1" state
    kill -0 "$pid" 2>/dev/null || return 1
    state="$(ps -o state= -p "$pid" 2>/dev/null)" || return 1
    [[ $state != Z* ]]
}

dump_diag() {
    printf -- '--- Hyprland stdout/stderr (tail) ---\n'
    tail -n 15 "$work/out.log" 2>/dev/null
    local log
    log="$(find "$work/rt/hypr" -name hyprland.log -print -quit 2>/dev/null)"
    if [[ -n $log ]]; then
        printf -- '--- hyprland.log (tail) ---\n'
        tail -n 15 "$log" 2>/dev/null
    fi
}

# --- guards -------------------------------------------------------------------

if ! command -v Hyprland >/dev/null 2>&1 || ! command -v hyprctl >/dev/null 2>&1; then
    pass "Hyprland or hyprctl is not installed; headless smoke test skipped"
    finish
    exit 0
fi

# --- render node detection ------------------------------------------------------

node=""
shopt -s nullglob
for candidate in "$DRM_DIR"/renderD*; do
    if [[ -r $candidate && -w $candidate ]]; then
        node="$candidate"
        break
    fi
done
shopt -u nullglob

if [[ -z $node ]]; then
    pass "no usable render node under $DRM_DIR; headless smoke test skipped"
    finish
    exit 0
fi

# The proprietary nvidia driver has no software-rendering path for a second
# private compositor: CBackend::create() fails on nvidia-drm with and without
# LIBGL_ALWAYS_SOFTWARE (observed 2026-12-17 on a GTX 1060 host that already
# runs a live session). Skip green with the reason instead of a permanent
# FAIL (task 162); open-driver hosts keep the software-rendering path below.
node_driver=""
sysfs_driver="/sys/class/drm/$(basename "$node")/device/driver"
if [[ -e $sysfs_driver ]]; then
    node_driver="$(basename "$(readlink "$sysfs_driver")" 2>/dev/null)"
fi
if [[ $node_driver == nvidia ]]; then
    pass "render node $node is nvidia-drm with no software-rendering path; headless smoke test skipped"
    finish
    exit 0
fi

# --- private config tree and runtime dir ----------------------------------------

mkdir -p "$work/home/.config/hypr" "$work/rt"
chmod 700 "$work/rt"

# Only hyprland.lua and look-and-feel.lua ship in the repo; every other config
# file is pcall-optional and its absence is the designed fallback path.
if ! cp "$HYPR_CONF"/*.lua "$work/home/.config/hypr/" 2>/dev/null ||
    [[ ! -f $work/home/.config/hypr/hyprland.lua ]]; then
    fail "could not stage the repo Hyprland config into the private tree"
    finish
    exit 1
fi

# --- start the private compositor ------------------------------------------------

HYPR_BIN="$(command -v Hyprland)"
HYPRLAND_CTL_BIN="$(command -v hyprctl)"

# env -i: the child sees no host session variables. AQ_NO_KMS_REQUIREMENT lets
# the render-only node serve as the GPU (wiki: Virtual GPU); AQ_DRM_DEVICES pins
# the node; LIBGL_ALWAYS_SOFTWARE=1 renders through llvmpipe; the crash
# reporter would only add core-dump noise to a failing run.
env -i \
    PATH=/usr/bin:/bin \
    HOME="$work/home" \
    XDG_RUNTIME_DIR="$work/rt" \
    AQ_NO_KMS_REQUIREMENT=1 \
    AQ_DRM_DEVICES="$node" \
    LIBGL_ALWAYS_SOFTWARE=1 \
    HYPRLAND_NO_CRASHREPORTER=1 \
    "$HYPR_BIN" >"$work/out.log" 2>&1 &
HYPR_PID=$!
printf 'INFO launched Hyprland on node %s (private config tree, private socket)\n' "$node"

# The instance directory appears early; .socket.sock is the hyprctl endpoint.
instance=""
deadline=$((SECONDS + 20))
while ((SECONDS < deadline)); do
    if ! pid_alive "$HYPR_PID"; then
        fail "Hyprland exited during startup on $node"
        dump_diag
        finish
        exit 1
    fi
    sock="$(find "$work/rt/hypr" -name .socket.sock -print -quit 2>/dev/null)"
    if [[ -n $sock ]]; then
        instance="$(basename "$(dirname "$sock")")"
        break
    fi
    sleep 0.2
done

if [[ -z $instance ]]; then
    fail "Hyprland created no hyprctl socket within 20s"
    dump_diag
    finish
    exit 1
fi
pass "hyprctl socket appeared under the private runtime dir"

# hyprctl against the private instance only: env -i keeps the host session away
# and HYPRLAND_INSTANCE_SIGNATURE pins the instance directory.
hypr() {
    env -i \
        PATH=/usr/bin:/bin \
        HOME="$work/home" \
        XDG_RUNTIME_DIR="$work/rt" \
        HYPRLAND_INSTANCE_SIGNATURE="$instance" \
        "$HYPRLAND_CTL_BIN" "$@"
}

# The socket can lag a moment behind the process; retry until the deadline.
hypr_wait() { # hypr_wait <seconds> <hyprctl args...>
    local deadline=$((SECONDS + $1))
    shift
    local out
    while ((SECONDS < deadline)); do
        if out="$(hypr "$@" 2>&1)"; then
            printf '%s' "$out"
            return 0
        fi
        sleep 0.2
    done
    printf '%s' "$out"
    return 1
}

# --- assertions ------------------------------------------------------------------

if ! pid_alive "$HYPR_PID"; then
    fail "Hyprland died right after startup"
    dump_diag
    finish
    exit 1
fi
pass "Hyprland process is up"

if ver="$(hypr_wait 10 version)"; then
    if [[ $ver == *Hyprland* ]]; then
        pass "hyprctl version answered"
    else
        fail "hyprctl version answered unexpectedly: $ver"
        dump_diag
    fi
else
    fail "hyprctl version did not answer: $ver"
    dump_diag
fi

# The render-only node has no KMS outputs, so the only display surface is the
# one the headless backend provides; a name-agnostic check because 0.57.2
# source does not pin the auto-created name (see the task notes). The answer
# can lag the socket: an output may appear a moment later (the fallback output
# arrives on a launch timer), so retry while the list is empty and fail only
# when a healthy compositor never ends up with one.
mons=""
mons_rc=1
mons_deadline=$((SECONDS + 10))
while ((SECONDS < mons_deadline)); do
    if mons="$(hypr -j monitors 2>&1)"; then
        mons_rc=0
        mons="${mons//[[:space:]]/}"
        [[ -n $mons && $mons != '[]' ]] && break
    fi
    sleep 0.2
done

if ((mons_rc != 0)); then
    fail "hyprctl monitors did not answer: $mons"
    dump_diag
elif [[ $mons == '[]' ]]; then
    fail "hyprctl monitors listed no outputs within 10s"
    dump_diag
else
    pass "hyprctl monitors answered with at least one output"
fi

# A Lua error in the config does not kill startup: it lands in the config-error
# list (emergency mode if no binds registered), so this is the Lua gate.
if errs="$(hypr_wait 10 configerrors)"; then
    errs="${errs//[[:space:]]/}"
    if [[ -z $errs ]]; then
        pass "config errors: none (the config's Lua evaluated cleanly)"
    else
        fail "the config reported errors: $errs"
        dump_diag
    fi
else
    fail "hyprctl configerrors did not answer: $errs"
    dump_diag
fi

if ((FAIL > 0)); then
    finish
    exit 1
fi

# The compositor must survive the checks, not just answer once.
sleep 2
if ! pid_alive "$HYPR_PID"; then
    fail "Hyprland died during the checks"
    dump_diag
    finish
    exit 1
fi
pass "Hyprland stayed up through the checks"

# --- teardown ----------------------------------------------------------------------

kill -TERM "$HYPR_PID"
exited=0
for ((i = 0; i < 50; i++)); do
    if ! pid_alive "$HYPR_PID"; then
        exited=1
        break
    fi
    sleep 0.2
done

if ((exited)); then
    wait "$HYPR_PID" 2>/dev/null
    HYPR_PID=""
    pass "Hyprland shut down on SIGTERM"
else
    fail "Hyprland ignored SIGTERM for 10s"
    kill -KILL "$HYPR_PID" 2>/dev/null
    HYPR_PID=""
    dump_diag
fi

finish
exit $?
