#!/usr/bin/env bash
# ui-shot.sh — visual self-check for Wayland clients: stage a repo config
# tree, run the client as an external Wayland client in a private headless
# gamescope session, capture the composited frame to a PNG and print its
# path (task 168). The agent reads the PNG before reporting UI changes
# (root AGENTS.md, Testing).
#
# The live session stays out of reach: every process runs under env -i with
# a private XDG_RUNTIME_DIR and HOME, and gamescope's socket name comes from
# its -R/--ready-fd file. The caller's PATH passes through so the client can
# come from anywhere (the test suite stubs gamescope/gamescopectl/clients
# through it). The headless backend needs no /dev/dri: lavapipe
# (vulkan-swrast) supplies the CPU Vulkan device and llvmpipe renders.
#
# Skips green (exit 0, one SKIP line) when a headless prerequisite is
# missing — the same guard set as tests/gamescope-render.sh: gamescope +
# gamescopectl, the software Vulkan ICD, the mesa EGL vendor file, and a
# writable /dev/udmabuf (lavapipe exposes VK_EXT_image_drm_format_modifier
# only with dma-buf support; gamescope aborts on its cursor texture without
# it).
#
# Known gaps, recorded instead of retried (details and stamps in
# docs/agents/tool-docs/gamescope.md):
# - gamescope 3.17 headless presents no frames in a session without an
#   xdg-toplevel window (the present path, and with it the queued
#   screenshot, is gated on painted layers): layer-shell clients that do
#   start — rofi, hyprlock on their Wayland backends — never get captured
#   and the capture below times out. Capture works for xdg-toplevel
#   clients (es2gears_wayland is the test's anchor).
# - waybar additionally dies at startup: it requires zxdg_output_manager_v1,
#   which gamescope 3.17 does not advertise, so this script fails on the
#   dead client during settle ("Failed to acquire required resources."),
#   before any capture is attempted.
# Fall back to property-level checks for the UI stack; say so in the report.
#
# Usage:
#   ui-shot.sh [--size WxH] [--settle SECS] CONFIG_DIR -- CLIENT [ARGS...]
#
#     CONFIG_DIR  repo config tree staged as ~/.config/<basename>
#                 ("-" for no staging). A staged tree with *.rasi files gets
#                 a stub colors.rasi, and a style.css importing colors.css
#                 gets a stub colors.css: the matugen output is generated,
#                 not in the repo (mirrors tests/gamescope-render.sh).
#     --size      session size, default 640x480
#     --settle    seconds the client renders before the capture, default 2;
#                 the client must stay up for the whole window
#
# Output contract: on success stdout carries exactly one line, "SHOT <path>"
# (diagnostics go to stderr); the work directory is kept so the PNG can be
# read afterwards. "SKIP <reason>" on the stdout guard path. Anything else
# is a FAIL line on stderr with rc 1 (the work directory is removed).
# Exit: 0 success or skip, 1 runtime failure, 2 usage error.
set -uo pipefail

EGL_MESA=/usr/share/glvnd/egl_vendor.d/50_mesa.json

usage() {
    cat <<'EOF'
Usage: ui-shot.sh [--size WxH] [--settle SECS] CONFIG_DIR -- CLIENT [ARGS...]

Renders CLIENT under a private headless gamescope session with CONFIG_DIR
staged as ~/.config/<basename>, captures the frame with gamescopectl and
prints the PNG path ("SHOT <path>").

  CONFIG_DIR  config tree to stage as ~/.config/<basename> ("-" for none);
              *.rasi and colors.css-importing style.css trees get stub
              matugen palettes so the client parses the real selectors
  --size      session size, default 640x480
  --settle    seconds the client renders before the capture, default 2

Skips (exit 0, SKIP line) when gamescope, gamescopectl, the software Vulkan
ICD, the mesa EGL vendor or /dev/udmabuf is missing.
EOF
}

# --- arguments -----------------------------------------------------------------

size=640x480
settle=2
config_dir=""

while (($# > 0)); do
    case "$1" in
        --size)
            [[ -n ${2:-} ]] || { printf 'ui-shot: --size needs WxH\n' >&2; exit 2; }
            size="$2"; shift 2 ;;
        --settle)
            [[ -n ${2:-} ]] || { printf 'ui-shot: --settle needs SECS\n' >&2; exit 2; }
            settle="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        --)        shift; break ;;
        -?*)       printf 'ui-shot: unknown option: %s\n' "$1" >&2; usage >&2; exit 2 ;;
        *)
            [[ -z $config_dir ]] || { printf 'ui-shot: unexpected argument: %s\n' "$1" >&2; exit 2; }
            config_dir="$1"
            shift
            ;;
    esac
done

client=("$@")
((${#client[@]})) || { printf 'ui-shot: no client command after --\n' >&2; exit 2; }
[[ -n $config_dir ]] || { printf 'ui-shot: CONFIG_DIR required (use "-" for no staging)\n' >&2; exit 2; }
[[ $config_dir == "-" || -d $config_dir ]] || { printf 'ui-shot: %s is not a directory\n' "$config_dir" >&2; exit 2; }
[[ $size =~ ^[0-9]+x[0-9]+$ ]] || { printf 'ui-shot: --size wants WxH, got %s\n' "$size" >&2; exit 2; }
[[ $settle =~ ^[0-9]+$ ]] || { printf 'ui-shot: --settle wants whole seconds, got %s\n' "$settle" >&2; exit 2; }

# --- guards: skip green when the headless prerequisites are missing ------------

missing=()
for tool in gamescope gamescopectl; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done
if ((${#missing[@]})); then
    printf 'SKIP missing tools:%s\n' "${missing[*]}"
    exit 0
fi

shopt -s nullglob
icd=(/usr/share/vulkan/icd.d/lvp_icd*.json)
shopt -u nullglob
((${#icd[@]})) || { printf 'SKIP no software Vulkan ICD (lvp_icd*.json)\n'; exit 0; }

[[ -f $EGL_MESA ]] || { printf 'SKIP no mesa EGL vendor (%s)\n' "$EGL_MESA"; exit 0; }

# lavapipe exposes VK_EXT_image_drm_format_modifier only with dma-buf
# support (udmabuf); without it gamescope aborts allocating its cursor
# texture.
[[ -w /dev/udmabuf ]] || { printf 'SKIP no writable /dev/udmabuf (lavapipe dma-buf)\n'; exit 0; }

# --- private tree ----------------------------------------------------------------

work="$(mktemp -d)"
RT="$work/rt"
HOME_DIR="$work/home"
ready="$work/ready"
GS_PID=""
CLIENT_PID=""

# A zombie still answers kill -0, so also check the process state.
pid_alive() {
    local pid="$1" state
    kill -0 "$pid" 2>/dev/null || return 1
    state="$(ps -o state= -p "$pid" 2>/dev/null)" || return 1
    [[ $state != Z* ]]
}

teardown() {
    local i
    if [[ -n $CLIENT_PID ]]; then
        kill -TERM "$CLIENT_PID" 2>/dev/null
        wait "$CLIENT_PID" 2>/dev/null
    fi
    if [[ -n $GS_PID ]]; then
        kill -TERM "$GS_PID" 2>/dev/null
        for ((i = 0; i < 50; i++)); do
            pid_alive "$GS_PID" || break
            sleep 0.2
        done
        if pid_alive "$GS_PID"; then
            kill -KILL "$GS_PID" 2>/dev/null
        fi
        wait "$GS_PID" 2>/dev/null
    fi
}

die() {
    printf 'FAIL %s\n' "$*" >&2
    printf -- '--- gamescope log (tail) ---\n' >&2
    tail -n 20 "$work/gamescope.log" >&2 2>/dev/null
    if [[ -f $work/client.log ]]; then
        printf -- '--- client log (tail) ---\n' >&2
        tail -n 10 "$work/client.log" >&2
    fi
    if [[ -f $work/capture.log ]]; then
        printf -- '--- capture log (tail) ---\n' >&2
        tail -n 5 "$work/capture.log" >&2
    fi
    exit 1
}

# The EXIT trap tears the session down on every path; only a success keeps
# the work directory, because the PNG inside it is the whole point.
# shellcheck disable=SC2329 # invoked by the EXIT trap below
cleanup() {
    local rc=$?
    teardown
    ((rc == 0)) || rm -rf "$work"
}
trap cleanup EXIT

mkdir -p "$RT" "$HOME_DIR"
chmod 700 "$RT"

# --- stage the repo config tree ---------------------------------------------------

if [[ $config_dir != "-" ]]; then
    staged="$HOME_DIR/.config/$(basename "$config_dir")"
    mkdir -p "$staged" || die "cannot stage $config_dir"
    cp -R "$config_dir"/. "$staged"/ || die "cannot copy $config_dir into the private HOME"

    # The matugen palettes are generated and absent from the repo: stub the
    # names the staged tree references so the client parses the real
    # selectors (same construction as tests/gamescope-render.sh).
    shopt -s nullglob
    rasi=("$staged"/*.rasi)
    shopt -u nullglob
    if ((${#rasi[@]})) && [[ ! -e $staged/colors.rasi ]]; then
        mapfile -t palette < <(
            grep -ohE '@[A-Za-z][A-Za-z0-9_-]*' "$staged"/*.rasi |
                sed 's/^@//' | sort -u | grep -vxE 'import|theme'
        )
        {
            printf '* {\n'
            for name in "${palette[@]}"; do
                printf '    %s: #000000;\n' "$name"
            done
            printf '}\n'
        } >"$staged/colors.rasi"
    fi

    if [[ -f $staged/style.css ]] && grep -q 'colors\.css' "$staged/style.css" \
        && [[ ! -e $staged/colors.css ]]; then
        mapfile -t palette < <(
            grep -ohE '@[A-Za-z][A-Za-z0-9_-]*' "$staged/style.css" |
                sed 's/^@//' | sort -u | grep -vxE 'import|define-color'
        )
        : >"$staged/colors.css"
        for name in "${palette[@]}"; do
            printf '@define-color %s #000000;\n' "$name" >>"$staged/colors.css"
        done
    fi
fi

# --- headless session -----------------------------------------------------------------

# gamescope opens the ready file without O_CREAT (steamcompmgr.cpp), so it
# must exist first; it writes "<nested X display> <wl display name>\n".
: >"$ready"

# A GPU-less session must not pick the NVIDIA EGL vendor: Xwayland crashes
# through libEGL_nvidia inside swrast and takes gamescope down on SIGTERM.
env -i \
    PATH="$PATH" \
    HOME="$HOME_DIR" \
    XDG_RUNTIME_DIR="$RT" \
    LIBGL_ALWAYS_SOFTWARE=1 \
    __EGL_VENDOR_LIBRARY_FILENAMES="$EGL_MESA" \
    gamescope --backend headless -W "${size%x*}" -H "${size#*x}" -R "$ready" \
    >"$work/gamescope.log" 2>&1 &
GS_PID=$!
printf 'INFO launched headless gamescope %s (private runtime dir)\n' "$size" >&2

sock=""
deadline=$((SECONDS + 20))
while ((SECONDS < deadline)); do
    if ! pid_alive "$GS_PID"; then
        die "gamescope exited during startup"
    fi
    if [[ -s $ready ]]; then
        sock="$(tail -n 1 "$ready" | awk '{print $NF}')"
        break
    fi
    sleep 0.2
done

[[ -n $sock ]] || die "gamescope wrote no Wayland socket name to the ready file within 20s"
[[ -S $RT/$sock ]] || die "no Wayland socket at $RT/$sock"
printf 'INFO session up (Wayland display %s)\n' "$sock" >&2

# --- client and capture -----------------------------------------------------------------

env -i \
    PATH="$PATH" \
    HOME="$HOME_DIR" \
    XDG_RUNTIME_DIR="$RT" \
    WAYLAND_DISPLAY="$sock" \
    __EGL_VENDOR_LIBRARY_FILENAMES="$EGL_MESA" \
    "${client[@]}" >"$work/client.log" 2>&1 &
CLIENT_PID=$!
printf 'INFO client %s running against the session (settling %ss)\n' "${client[0]}" "$settle" >&2

rc=0
deadline=$((SECONDS + settle))
while ((SECONDS < deadline)); do
    pid_alive "$CLIENT_PID" || break
    sleep 0.2
done
if ! pid_alive "$CLIENT_PID"; then
    wait "$CLIENT_PID"
    rc=$?
    die "client ${client[0]} exited during settle (rc=$rc)"
fi

# gamescopectl talks to the session over GAMESCOPE_WAYLAND_DISPLAY (the wl
# display name from the ready file); the request is asynchronous — gamescope
# queues it (steamcompmgr.cpp cc_screenshot) and writes the PNG server-side
# on a compositor frame, usually within a fraction of a second but not
# guaranteed: poll for the file instead of checking right after the exit.
shot="$work/shot.png"
if ! env -i \
    PATH="$PATH" \
    HOME="$HOME_DIR" \
    XDG_RUNTIME_DIR="$RT" \
    GAMESCOPE_WAYLAND_DISPLAY="$sock" \
    __EGL_VENDOR_LIBRARY_FILENAMES="$EGL_MESA" \
    gamescopectl screenshot "$shot" >"$work/capture.log" 2>&1; then
    die "gamescopectl screenshot failed"
fi
deadline=$((SECONDS + 10))
until [[ -s $shot ]]; do
    if ((SECONDS >= deadline)); then
        die "gamescopectl exited 0 but wrote no shot file ($shot) within 10s: headless gamescope presents no frames without an xdg-toplevel window (layer-shell-only clients cannot be captured; see docs/agents/tool-docs/gamescope.md)"
    fi
    sleep 0.2
done

teardown
CLIENT_PID=""
GS_PID=""

printf 'SHOT %s\n' "$shot"
exit 0
