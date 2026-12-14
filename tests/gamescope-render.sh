#!/usr/bin/env bash
# GUI app render test under headless gamescope: starts gamescope with its
# headless backend on a private runtime dir, runs the repo's apps as external
# Wayland clients and asserts they come up and stay up, then tears the session
# down. Skips green when gamescope, the software Vulkan ICD, or an app is
# missing (the sandbox without vulkan-swrast).
#
# The live session stays out of reach: every process runs under env -i with a
# private XDG_RUNTIME_DIR and HOME, gamescope's socket name comes from its
# -R/--ready-fd file, and no window is ever mapped on the host compositor.
# The headless backend needs no /dev/dri: lavapipe (vulkan-swrast) provides a
# CPU Vulkan device and llvmpipe renders.
#
# Known protocol gaps, recorded instead of asserted:
# - waybar 0.16 requires zxdg_output_manager_v1 (Client::bindInterfaces throws
#   "Failed to acquire required resources." without it) and gamescope 3.17.1
#   does not advertise it; the test attempts waybar and records that message.
#   It fails if waybar exits for any other reason or starts.
# - rofi initialises its window modi at startup and warns that
#   wlr-foreign-toplevel-management is missing; the warning is non-fatal.
# - Without a mesa EGL vendor pin, Xwayland segfaults through libEGL_nvidia
#   under swrast at startup and on SIGTERM; the guard skips when the mesa
#   vendor file is absent.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROFI_CONF="$ROOT/modules/rofi/home/.config/rofi"
WAYBAR_CONF="$ROOT/modules/waybar/home/.config/waybar"
EGL_MESA=/usr/share/glvnd/egl_vendor.d/50_mesa.json
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }
info() { printf 'INFO %s\n' "$*"; }

work="$(mktemp -d)"
RT="$work/rt"
HOME_DIR="$work/home"
GS_PID=""

# shellcheck disable=SC2329 # invoked by the EXIT trap below
cleanup() {
    if [[ -n $GS_PID ]]; then
        kill -KILL "$GS_PID" 2>/dev/null
    fi
    rm -rf "$work"
}
trap cleanup EXIT

finish() {
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    ((FAIL == 0))
}

# A zombie still answers kill -0, so also check the process state.
pid_alive() {
    local pid="$1" state
    kill -0 "$pid" 2>/dev/null || return 1
    state="$(ps -o state= -p "$pid" 2>/dev/null)" || return 1
    [[ $state != Z* ]]
}

dump_diag() {
    printf -- '--- gamescope stdout/stderr (tail) ---\n'
    tail -n 20 "$work/gamescope.log" 2>/dev/null
    [[ -f $work/client.log ]] && { printf -- '--- last client log ---\n'; tail -n 10 "$work/client.log"; }
}

# --- guards -------------------------------------------------------------------

missing=""
for tool in gamescope es2gears_wayland rofi; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
if [[ -n $missing ]]; then
    pass "not installed:$missing; headless render test skipped"
    finish
    exit 0
fi

shopt -s nullglob
icd=()
for candidate in /usr/share/vulkan/icd.d/lvp_icd*.json; do
    icd+=("$candidate")
done
shopt -u nullglob
if ((${#icd[@]} == 0)); then
    pass "no software Vulkan ICD (lvp_icd*.json); headless render test skipped"
    finish
    exit 0
fi

if [[ ! -f $EGL_MESA ]]; then
    pass "no mesa EGL vendor ($EGL_MESA); headless render test skipped"
    finish
    exit 0
fi

# lavapipe exposes VK_EXT_image_drm_format_modifier only with dma-buf support
# (udmabuf); without it gamescope aborts allocating its cursor texture.
if [[ ! -w /dev/udmabuf ]]; then
    pass "no writable /dev/udmabuf (lavapipe dma-buf); headless render test skipped"
    finish
    exit 0
fi

# --- private tree and headless session -----------------------------------------

mkdir -p "$RT" "$HOME_DIR"
chmod 700 "$RT"

ready="$work/ready"
# gamescope opens the ready file without O_CREAT (steamcompmgr.cpp), so it must
# exist first; it writes "<nested X display> <wl display name>\n" when ready.
: >"$ready"

# A GPU-less session must not pick the NVIDIA EGL vendor: Xwayland crashes
# through libEGL_nvidia inside swrast and takes gamescope down on SIGTERM.
env -i \
    PATH=/usr/bin:/bin \
    HOME="$HOME_DIR" \
    XDG_RUNTIME_DIR="$RT" \
    LIBGL_ALWAYS_SOFTWARE=1 \
    __EGL_VENDOR_LIBRARY_FILENAMES="$EGL_MESA" \
    gamescope --backend headless -W 640 -H 480 -R "$ready" >"$work/gamescope.log" 2>&1 &
GS_PID=$!
info "launched gamescope headless (private runtime dir, ready file $ready)"

sock=""
deadline=$((SECONDS + 20))
while ((SECONDS < deadline)); do
    if ! pid_alive "$GS_PID"; then
        fail "gamescope exited during startup"
        dump_diag
        finish
        exit 1
    fi
    if [[ -s $ready ]]; then
        sock="$(tail -n 1 "$ready" | awk '{print $NF}')"
        break
    fi
    sleep 0.2
done

if [[ -z $sock ]]; then
    fail "gamescope wrote no Wayland socket name to the ready file within 20s"
    dump_diag
    finish
    exit 1
fi
pass "gamescope reported the Wayland socket name ($sock)"

if [[ -S $RT/$sock ]]; then
    pass "the Wayland socket exists in the private runtime dir"
else
    fail "no socket at $RT/$sock"
    dump_diag
    finish
    exit 1
fi

# --- repo rofi theme with a palette stub -----------------------------------------

# colors.rasi is matugen-generated and absent from the repo; stage the theme
# files plus a stub palette so rofi parses the real selectors.
rofi_dir="$HOME_DIR/.config/rofi"
mkdir -p "$rofi_dir"
if ! cp "$ROFI_CONF"/*.rasi "$rofi_dir/" 2>/dev/null; then
    fail "could not stage the repo rofi theme"
    finish
    exit 1
fi
mapfile -t palette < <(
    grep -ohE '@[A-Za-z][A-Za-z0-9_-]*' "$rofi_dir"/*.rasi |
        sed 's/^@//' | sort -u | grep -vxE 'import|theme'
)
{
    printf '* {\n'
    for name in "${palette[@]}"; do
        printf '    %s: #000000;\n' "$name"
    done
    printf '}\n'
} >"$rofi_dir/colors.rasi"

# --- client liveness --------------------------------------------------------------

# run_client <label> <seconds> <command...> — the client must stay up for the
# whole window and log no connection failure; a client that exits on its own is
# the failure, whatever its status. Terminates the client with SIGTERM after.
run_client() {
    local label="$1" seconds="$2"
    shift 2
    env -i \
        PATH=/usr/bin:/bin \
        HOME="$HOME_DIR" \
        XDG_RUNTIME_DIR="$RT" \
        WAYLAND_DISPLAY="$sock" \
        __EGL_VENDOR_LIBRARY_FILENAMES="$EGL_MESA" \
        "$@" >"$work/client.log" 2>&1 &
    local pid=$! deadline rc=0
    deadline=$((SECONDS + seconds))
    while ((SECONDS < deadline)); do
        pid_alive "$pid" || break
        sleep 0.2
    done
    if ! pid_alive "$pid"; then
        wait "$pid"
        rc=$?
        fail "$label exited on its own (rc=$rc) instead of staying up"
        dump_diag
        return 1
    fi
    if grep -qiE 'failed to (connect|open)|cannot open display' "$work/client.log"; then
        fail "$label logged a connection failure"
        dump_diag
        return 1
    fi
    pass "$label stayed up for ${seconds}s against the headless session"
    kill -TERM "$pid" 2>/dev/null
    wait "$pid" 2>/dev/null
    return 0
}

run_client es2gears_wayland 3 es2gears_wayland
run_client rofi 3 rofi -show run

# --- waybar: attempt and record the protocol gap -----------------------------------

# The repo waybar config imports the matugen-generated colors.css; stage the
# config with a stub palette so a start is not blocked by a missing file. The
# attempt distinguishes the known xdg-output gap from a real regression: any
# other exit, or an unexpected start, fails.
if ! command -v waybar >/dev/null 2>&1; then
    info "waybar not installed; skipped"
else
    waybar_dir="$HOME_DIR/.config/waybar"
    mkdir -p "$waybar_dir"
    if ! cp "$WAYBAR_CONF/config.jsonc" "$WAYBAR_CONF/style.css" "$waybar_dir/" 2>/dev/null; then
        fail "could not stage the repo waybar config"
    else
        mapfile -t palette < <(
            grep -ohE '@[A-Za-z][A-Za-z0-9_-]*' "$waybar_dir/style.css" |
                sed 's/^@//' | sort -u | grep -vxE 'import|define-color'
        )
        : >"$waybar_dir/colors.css"
        for name in "${palette[@]}"; do
            printf '@define-color %s #000000;\n' "$name" >>"$waybar_dir/colors.css"
        done

        env -i \
            PATH=/usr/bin:/bin \
            HOME="$HOME_DIR" \
            XDG_RUNTIME_DIR="$RT" \
            WAYLAND_DISPLAY="$sock" \
            __EGL_VENDOR_LIBRARY_FILENAMES="$EGL_MESA" \
            waybar -c "$waybar_dir/config.jsonc" -s "$waybar_dir/style.css" >"$work/waybar.log" 2>&1 &
        waybar_pid=$!
        deadline=$((SECONDS + 3))
        while ((SECONDS < deadline)); do
            pid_alive "$waybar_pid" || break
            sleep 0.2
        done
        if pid_alive "$waybar_pid"; then
            pass "waybar stayed up against the headless session"
            kill -TERM "$waybar_pid" 2>/dev/null
            wait "$waybar_pid" 2>/dev/null
        else
            wait "$waybar_pid"
            waybar_rc=$?
            if grep -qF "Failed to acquire required resources." "$work/waybar.log"; then
                info "waybar did not start (rc=$waybar_rc): gamescope 3.17.1 advertises no zxdg_output_manager_v1, required by waybar 0.16"
            else
                fail "waybar exited for an unexpected reason (rc=$waybar_rc)"
                tail -n 10 "$work/waybar.log" 2>/dev/null
            fi
        fi
    fi
fi

if ((FAIL > 0)); then
    finish
    exit 1
fi

# The compositor must survive the clients, not just start once.
if ! pid_alive "$GS_PID"; then
    fail "gamescope died while the clients were running"
    dump_diag
    finish
    exit 1
fi
pass "gamescope stayed up through the client checks"

# --- teardown ----------------------------------------------------------------------

kill -TERM "$GS_PID"
exited=0
for ((i = 0; i < 50; i++)); do
    if ! pid_alive "$GS_PID"; then
        exited=1
        break
    fi
    sleep 0.2
done

if ((exited)); then
    wait "$GS_PID" 2>/dev/null
    rc=$?
    GS_PID=""
    if ((rc == 0)); then
        pass "gamescope shut down on SIGTERM with status 0"
    else
        fail "gamescope exited with status $rc on SIGTERM"
        dump_diag
    fi
else
    fail "gamescope ignored SIGTERM for 10s"
    kill -KILL "$GS_PID" 2>/dev/null
    GS_PID=""
    dump_diag
fi

finish
exit $?
