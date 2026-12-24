#!/usr/bin/env bash
# hypridle runs as a user service, and screen-off uses the Hyprland 0.57 Lua
# dispatcher instead of the removed `dpms off` string form.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/idle/.local/bin/idle-tune.sh"
STATIC="$ROOT/modules/idle/.config/hypr/hypridle.conf.in"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/config" "$work/state" "$work/run"
printf '#!/bin/sh\nprintf "started\\n" >>"%s/direct-hypridle"\n' "$work" >"$work/bin/hypridle"
chmod +x "$work/bin/hypridle"

cat >"$work/bin/systemctl" <<'SYSTEMCTL'
#!/bin/sh
printf '%s\n' "$*" >>"$SYSTEMCTL_LOG"
case "$*" in
    *list-unit-files*)
        [[ ${UNIT_EXISTS:-1} == 1 ]] || exit 1
        printf 'hypridle.service enabled\n'
        ;;
    *is-enabled*) [[ ${SERVICE_ENABLED:-1} == 1 ]] ;;
    *is-active*)  [[ ${SERVICE_ACTIVE:-1} == 1 ]] ;;
    *disable*)    [[ ${DISABLE_FAIL:-0} != 1 ]] ;;
    *) exit 0 ;;
esac
SYSTEMCTL
chmod +x "$work/bin/systemctl"

# `pgrep` / `pkill` are used by `idle-tune.sh` (is_running / restart kill).
# Stub early so they never touch the real process table; PGREP_EXIT lets a
# test simulate a stopped daemon.
cat >"$work/bin/pgrep" <<'PGREP'
#!/bin/sh
printf '%s\n' "$*" >>"$PGREP_LOG"
exit "${PGREP_EXIT:-0}"
PGREP
cat >"$work/bin/pkill" <<'PKILL'
#!/bin/sh
printf '%s\n' "$*" >>"$PKILL_LOG"
exit 0
PKILL
chmod +x "$work/bin/pgrep" "$work/bin/pkill"
export PGREP_LOG="$work/pgrep.log"
export PKILL_LOG="$work/pkill.log"

export PATH="$work/bin:$PATH"
export HOME="$work/home"
export XDG_CONFIG_HOME="$work/config"
export XDG_STATE_HOME="$work/state"
export XDG_RUNTIME_DIR="$work/run"
export IDLE_POWER=battery
export SYSTEMCTL_LOG="$work/systemctl.log"
export UNIT_EXISTS=1
export SERVICE_ENABLED=1
export SERVICE_ACTIVE=1

run_idle() { "$SCRIPT" "$@" >/dev/null 2>&1; }

# A direct restart runs the hypridle stub in the background (setsid &): poll
# for its start marker instead of racing the write.
wait_for_restart() {
    for _ in $(seq 1 50); do
        [[ -e $work/direct-hypridle ]] && return 0
        sleep 0.02
    done
    return 1
}

# --- rendered configuration -------------------------------------------------

# Hyprland 0.57 removed the old string form of the screen-power dispatcher;
# the shipped template must not resurrect it. The rendered-config checks
# below cover the guarded screen-off/suspend commands idle-tune emits.
if ! grep -Eq 'dpms\("|hyprctl dispatch dpms' "$STATIC"; then
    pass "the shipped template avoids the removed DPMS string form"
else
    fail "the shipped template uses the removed DPMS string form"
fi

run_idle apply --profile battery
config="$XDG_CONFIG_HOME/hypr/hypridle.conf"
if grep -q 'on-timeout = lock-screen.sh screen-off' "$config" &&
    grep -q 'on-timeout = lock-screen.sh suspend' "$config" &&
    grep -q 'lock-screen.sh unlocked' "$config" &&
    ! grep -Eq 'dpms\("|hyprctl dispatch dpms|on_unlock_cmd' "$config"; then
    pass "idle-tune renders the guarded screen-off and suspend commands"
else
    fail "rendered config bypasses the guarded helper"
fi
rendered_dim="$(sed -n '/timeout = 150/,/^}/p' "$config")"
if [[ $rendered_dim == *'idle-dim.sh dim'* &&
    $rendered_dim == *'idle-dim.sh restore'* &&
    $rendered_dim != *'screen-off'* ]] &&
    grep -q 'after_sleep_cmd = lock-screen.sh resume' "$config" &&
    grep -q 'condition_cmd = lock-screen.sh can-suspend' "$config" &&
    grep -q 'inhibit_sleep = 3' "$config"; then
    pass "idle-tune renders a brightness dim and restores the panel after sleep"
else
    fail "rendered dim stage: $rendered_dim"
fi

# A checkout from before the .in rename linked this path into the repository.
# Rendering must replace the link, not edit the tracked file through it.
printf 'tracked\n' >"$work/repo-hypridle.conf"
rm -f "$config"
ln -s "$work/repo-hypridle.conf" "$config"
run_idle apply --profile battery
if [[ ! -L $config && $(<"$work/repo-hypridle.conf") == tracked ]]; then
    pass "idle-tune replaces a legacy symlink instead of writing through it"
else
    fail "idle-tune wrote through the repository symlink"
fi

# --- service control -------------------------------------------------------

# The installer parses module.conf by sourcing it (load_module_conf in
# install.sh); read SERVICES the same way instead of matching the line text.
# shellcheck source=/dev/null
# shellcheck disable=SC2153 # SERVICES is assigned by the sourced module.conf
services="$( . "$ROOT/modules/idle/module.conf" && printf '%s\n' "${SERVICES[*]}")"
if [[ $services == hypridle.service ]]; then
    pass "the idle module declares hypridle.service"
else
    fail "the idle module does not enable hypridle.service: '$services'"
fi

# The marker is the only source of truth for idle on/off: present = disabled,
# absent = enabled. The unit gate and every command below key off it.
MARKER="$XDG_STATE_HOME/dotfiles/idle-disabled"
marker_state() { [[ -e $MARKER ]] && echo present || echo absent; }

: >"$SYSTEMCTL_LOG"
rm -f "$MARKER"
SERVICE_ENABLED=0 run_idle enable
if grep -q -- '--user enable --now hypridle.service' "$SYSTEMCTL_LOG" &&
    [[ ! -e $MARKER ]]; then
    pass "enable removes the marker and starts the user service"
else
    fail "enable did not start the service: log=$(cat "$SYSTEMCTL_LOG") marker=$(marker_state)"
fi

# The stored state keeps the timer values only; the enabled flag is gone.
run_idle set --battery-dim 120
if grep -q '^BATTERY_DIM=120' "$XDG_STATE_HOME/dotfiles/idle.conf" &&
    ! grep -q '^ENABLED=' "$XDG_STATE_HOME/dotfiles/idle.conf"; then
    pass "the stored state carries timers only, no enabled flag"
else
    fail "state file: $(cat "$XDG_STATE_HOME/dotfiles/idle.conf")"
fi

: >"$SYSTEMCTL_LOG"
SERVICE_ACTIVE=0 PGREP_EXIT=1 run_idle disable
if grep -q -- '--user disable --now hypridle.service' "$SYSTEMCTL_LOG" &&
    [[ -e $MARKER ]]; then
    pass "disable creates the marker and stops the user service"
else
    fail "disable did not stop the service: log=$(cat "$SYSTEMCTL_LOG") marker=$(marker_state)"
fi

# A failed disable must never claim success: the marker rolls back and the
# error is reported (a failed unit stop here exits 1).
rm -f "$MARKER"
out="$(DISABLE_FAIL=1 SERVICE_ACTIVE=0 PGREP_EXIT=1 "$SCRIPT" disable 2>&1)"; rc=$?
if ((rc != 0)) && [[ ! -e $MARKER ]] && [[ $out == *'could not disable'* ]]; then
    pass "a failed disable rolls the marker back and reports an error"
else
    fail "failed disable leaked state: rc=$rc marker=$(marker_state) out=[$out]"
fi

# Same rollback when the stop command succeeds but the unit stays active.
rm -f "$MARKER"
out="$(SERVICE_ACTIVE=1 PGREP_EXIT=1 "$SCRIPT" disable 2>&1)"; rc=$?
if ((rc != 0)) && [[ ! -e $MARKER ]] && [[ $out == *'could not disable'* ]]; then
    pass "a still-active unit rolls the marker back"
else
    fail "still-active disable leaked state: rc=$rc marker=$(marker_state) out=[$out]"
fi

# The manual guard stays a no-op while the marker is present.
rm -f "$MARKER"
touch "$MARKER"
: >"$SYSTEMCTL_LOG"
run_idle run
if [[ ! -s $SYSTEMCTL_LOG ]]; then
    pass "run is a no-op while the marker is present"
else
    fail "run touched idle while disabled: $(cat "$SYSTEMCTL_LOG")"
fi

# Toggle flips through the marker, matching the unit gate.
touch "$MARKER"
: >"$SYSTEMCTL_LOG"
SERVICE_ENABLED=0 run_idle toggle
if [[ ! -e $MARKER ]] &&
    grep -q -- '--user enable --now hypridle.service' "$SYSTEMCTL_LOG"; then
    pass "toggle enables when the marker is present"
else
    fail "toggle did not enable: log=$(cat "$SYSTEMCTL_LOG") marker=$(marker_state)"
fi

# Status reads the marker, not the state file.
rm -f "$MARKER"
out="$("$SCRIPT" status 2>&1)"
[[ $out == *'enabled: 1'* ]] || fail "status with no marker: $out"
touch "$MARKER"
out="$("$SCRIPT" status 2>&1)"
[[ $out == *'enabled: 0'* ]] || fail "status with marker: $out"
rm -f "$MARKER"

# --- rendered unit -----------------------------------------------------------

# The repo unit shadows the package unit and gates startup on the marker;
# everything else mirrors /usr/lib/systemd/user/hypridle.service.
UNIT="$ROOT/modules/idle/.config/systemd/user/hypridle.service.in"
if grep -q 'ConditionPathExists=!@STATE_DIR@/idle-disabled' "$UNIT" &&
    grep -q 'ExecStart=/usr/bin/hypridle' "$UNIT" &&
    grep -q 'Restart=on-failure' "$UNIT" &&
    grep -q 'ConditionEnvironment=WAYLAND_DISPLAY' "$UNIT" &&
    grep -q 'PartOf=graphical-session.target' "$UNIT" &&
    grep -q 'After=graphical-session.target' "$UNIT" &&
    grep -q 'WantedBy=graphical-session.target' "$UNIT"; then
    pass "the unit template mirrors the package unit and gates on the marker"
else
    fail "unit template: $(grep -E 'ExecStart|Restart|Condition|PartOf|After|WantedBy' "$UNIT" | tr '\n' ';')"
fi

# The install renders the template: @STATE_DIR@ resolves to the state
# directory the marker lives in, so the gate watches the same file.
rendered_unit="$work/home/.config/systemd/user/hypridle.service"
(
    export DOTFILES_DIR="$ROOT" REAL_HOME="$HOME"
    export STATE_FILE="$work/managed.tsv" BACKUP_DIR="$work/backup"
    export VERBOSE=0 ASSUME_YES=1 DRY_RUN=0 UI_FONT="TestFont"
    export CURSOR_THEME="" CURSOR_SIZE="" CONTROL_CENTER_BIND="" UI_SIZE=""
    export MONO_FONT="" MONO_SIZE="" ICON_THEME="" GTK_THEME=""
    export QT_UI_FONT5="" QT_UI_FONT6="" QT_MONO_FONT5="" QT_MONO_FONT6=""
    export TERMINAL_APP="" TERMINAL_SERVICE=""
    # shellcheck source=/dev/null
    source "$ROOT/lib/common.sh"
    # shellcheck source=/dev/null
    source "$ROOT/lib/install.sh"
    render_template "$UNIT" "$rendered_unit"
) >/dev/null 2>&1
if grep -q "ConditionPathExists=!$XDG_STATE_HOME/dotfiles/idle-disabled" "$rendered_unit"; then
    pass "the rendered unit gates on the resolved state directory"
else
    fail "rendered unit: $(grep ConditionPathExists "$rendered_unit" 2>/dev/null || echo 'not rendered')"
fi

: >"$SYSTEMCTL_LOG"
rm -f "$work/direct-hypridle"
SERVICE_ENABLED=1 SERVICE_ACTIVE=0 run_idle run
if grep -q -- '--user start hypridle.service' "$SYSTEMCTL_LOG" &&
    [[ ! -e $work/direct-hypridle ]]; then
    pass "autostart starts the unit and not a second daemon"
else
    fail "autostart started a duplicate hypridle: $(cat "$SYSTEMCTL_LOG")"
fi

# A machine upgrading from the autostart-only setup has the unit disabled.
: >"$SYSTEMCTL_LOG"
SERVICE_ENABLED=0 run_idle run
if grep -q -- '--user enable --now hypridle.service' "$SYSTEMCTL_LOG" &&
    [[ ! -e $work/direct-hypridle ]]; then
    pass "autostart enables a disabled unit instead of forking hypridle"
else
    fail "autostart did not migrate to the unit: $(cat "$SYSTEMCTL_LOG")"
fi

# Without the packaged unit the old direct start still works.
: >"$SYSTEMCTL_LOG"
rm -f "$work/direct-hypridle"
UNIT_EXISTS=0 run_idle run
if [[ -e $work/direct-hypridle ]] &&
    ! grep -Eq -- '--user (enable|start|restart|disable)' "$SYSTEMCTL_LOG"; then
    pass "autostart falls back to running hypridle directly"
else
    fail "direct fallback did not run: $(cat "$SYSTEMCTL_LOG")"
fi

# Applying a profile restarts an active unit so it reloads the new timers.
: >"$SYSTEMCTL_LOG"
UNIT_EXISTS=1 SERVICE_ACTIVE=1 run_idle apply --profile ac
if grep -q -- '--user restart hypridle.service' "$SYSTEMCTL_LOG"; then
    pass "applying a profile restarts the service"
else
    fail "apply did not restart the service: $(cat "$SYSTEMCTL_LOG")"
fi

# Without the unit, apply must restart the running daemon instead of
# signalling it: hypridle 0.1.8 registers no signal handlers, so SIGUSR1's
# default action (Term) would kill it (task 160).
: >"$PKILL_LOG"
rm -f "$work/direct-hypridle"
UNIT_EXISTS=0 run_idle apply --profile battery
if wait_for_restart && grep -qx -- '-x hypridle' "$PKILL_LOG" &&
    ! grep -q 'USR1' "$PKILL_LOG"; then
    pass "apply without the unit restarts the running hypridle directly"
else
    fail "apply without the unit did not restart hypridle: pkill=$(tr '\n' ';' <"$PKILL_LOG")"
fi

# A stopped hypridle stays stopped: apply must not signal or start it.
: >"$PKILL_LOG"
rm -f "$work/direct-hypridle"
UNIT_EXISTS=0 PGREP_EXIT=1 run_idle apply --profile ac
if wait_for_restart || [[ -s $PKILL_LOG ]]; then
    fail "apply touched a stopped hypridle: pkill=$(tr '\n' ';' <"$PKILL_LOG")"
else
    pass "apply leaves a stopped hypridle alone"
fi

# A running daemon whose binary vanished must not be killed: warn and
# leave it alone (task 160). The PATH below keeps every tool apply uses
# except hypridle itself.
mkdir -p "$work/nobin"
ln -s "$(command -v bash)" "$work/nobin/bash"
for tool in cmp cp date dirname grep install mktemp mkdir pgrep \
    pkill rm systemctl; do
    ln -s "$(command -v "$tool")" "$work/nobin/$tool"
done
: >"$PKILL_LOG"
rm -f "$work/direct-hypridle"
out="$(UNIT_EXISTS=0 PATH="$work/nobin" "$SCRIPT" apply --profile battery 2>&1)"
warned=0
[[ $out == *'not installed'* ]] && warned=1
if ((warned)) && ! wait_for_restart && [[ ! -s $PKILL_LOG ]]; then
    pass "apply warns and keeps the daemon when hypridle is missing"
else
    fail "apply mishandled a missing hypridle binary: out=[$out] pkill=$(tr '\n' ';' <"$PKILL_LOG")"
fi

# --- resume guard -----------------------------------------------------------

LOCK="$ROOT/modules/hypr/.local/bin/lock-screen.sh"
mkdir -p "$work/lock-state/dotfiles"
date +%s >"$work/lock-state/dotfiles/resumed-at"
if ! XDG_STATE_HOME="$work/lock-state" "$LOCK" can-dpms-off; then
    pass "the DPMS-off listener is skipped just after a resume"
else
    fail "can-dpms-off allowed an immediate screen-off after resume"
fi
printf '%s\n' "$(($(date +%s) - 60))" >"$work/lock-state/dotfiles/resumed-at"
if XDG_STATE_HOME="$work/lock-state" "$LOCK" can-dpms-off; then
    pass "the DPMS-off listener works again after the resume guard expires"
else
    fail "can-dpms-off stayed blocked a minute after resume"
fi
date +%s >"$work/lock-state/dotfiles/resumed-at"
if ! XDG_STATE_HOME="$work/lock-state" "$LOCK" can-suspend; then
    pass "the suspend listener is skipped just after a resume"
else
    fail "can-suspend allowed an immediate re-suspend after resume"
fi
printf '%s\n' "$(($(date +%s) - 60))" >"$work/lock-state/dotfiles/resumed-at"
if XDG_STATE_HOME="$work/lock-state" "$LOCK" can-suspend; then
    pass "the suspend listener works again after the resume guard expires"
else
    fail "can-suspend stayed blocked a minute after resume"
fi

mkdir -p "$work/lock-bin"
printf '#!/bin/sh\nexit 0\n' >"$work/lock-bin/hyprlock"
printf '#!/bin/sh\nexit 1\n' >"$work/lock-bin/pgrep"
printf '#!/bin/sh\nprintf "hyprctl %%s\\n" "$*" >>"%s/lock-calls"\n' "$work" >"$work/lock-bin/hyprctl"
printf '#!/bin/sh\nprintf "idle-dim %%s\\n" "$*" >>"%s/lock-calls"\n' "$work" >"$work/lock-bin/idle-dim.sh"
chmod +x "$work/lock-bin"/*
XDG_STATE_HOME="$work/lock-state" PATH="$work/lock-bin:$PATH" "$LOCK" lock
if grep -q 'hyprctl dispatch hl.dsp.dpms({ action = "on" })' "$work/lock-calls" &&
    grep -q 'idle-dim restore' "$work/lock-calls"; then
    pass "unlocking restores DPMS and the backlight"
else
    fail "the locker did not restore the panel: $(cat "$work/lock-calls" 2>/dev/null)"
fi

: >"$work/lock-calls"
date +%s >"$work/lock-state/dotfiles/resumed-at"
XDG_STATE_HOME="$work/lock-state" PATH="$work/lock-bin:$PATH" "$LOCK" screen-off
if [[ ! -s $work/lock-calls ]]; then
    pass "screen-off is skipped just after a resume"
else
    fail "screen-off fired right after a resume: $(cat "$work/lock-calls")"
fi
printf '%s\n' "$(($(date +%s) - 60))" >"$work/lock-state/dotfiles/resumed-at"
XDG_STATE_HOME="$work/lock-state" PATH="$work/lock-bin:$PATH" "$LOCK" screen-off
if grep -q 'hyprctl dispatch hl.dsp.dpms({ action = "off" })' "$work/lock-calls"; then
    pass "screen-off powers the panel off once the guard expires"
else
    fail "screen-off did not power the panel off: $(cat "$work/lock-calls")"
fi

: >"$SYSTEMCTL_LOG"
date +%s >"$work/lock-state/dotfiles/resumed-at"
XDG_STATE_HOME="$work/lock-state" PATH="$work/lock-bin:$PATH" "$LOCK" suspend
if ! grep -qx suspend "$SYSTEMCTL_LOG"; then
    pass "suspend is skipped just after a resume"
else
    fail "suspend fired right after a resume"
fi
printf '%s\n' "$(($(date +%s) - 60))" >"$work/lock-state/dotfiles/resumed-at"
XDG_STATE_HOME="$work/lock-state" PATH="$work/lock-bin:$PATH" "$LOCK" suspend
if grep -qx suspend "$SYSTEMCTL_LOG"; then
    pass "suspend works once the guard expires"
else
    fail "suspend did not run after the guard expired"
fi

# --- brightness dim ---------------------------------------------------------

DIM="$ROOT/modules/idle/.local/bin/idle-dim.sh"
mkdir -p "$work/dim-bin" "$work/dim-state" "$work/empty-bin"
ln -s "$(command -v bash)" "$work/empty-bin/bash"
cat >"$work/dim-bin/brightnessctl" <<'DIMSTUB'
#!/bin/sh
printf '%s\n' "$*" >>"$DIM_CALLS"
case "$1" in
    -m) printf 'intel_backlight,backlight,0,%s%%,1000\n' "${BRIGHT_CURRENT:-50}" ;;
esac
DIMSTUB
export DIM_CALLS="$work/dim-calls"
chmod +x "$work/dim-bin/brightnessctl"
BRIGHT_CURRENT=50 XDG_STATE_HOME="$work/dim-state" PATH="$work/dim-bin:$PATH" "$DIM" dim
if grep -q -- '-s set 15%' "$work/dim-calls" &&
    [[ -e $work/dim-state/dotfiles/idle-dim ]]; then
    pass "dim saves and lowers the backlight"
else
    fail "dim calls: $(cat "$work/dim-calls" 2>/dev/null)"
fi
XDG_STATE_HOME="$work/dim-state" PATH="$work/dim-bin:$PATH" "$DIM" restore
if grep -q -- '-r' "$work/dim-calls" &&
    [[ ! -e $work/dim-state/dotfiles/idle-dim ]]; then
    pass "restore returns to the saved backlight"
else
    fail "restore calls: $(cat "$work/dim-calls" 2>/dev/null)"
fi
rm -f "$work/dim-calls"
XDG_STATE_HOME="$work/dim-state" PATH="$work/empty-bin" "$DIM" dim
if [[ ! -e $work/dim-calls && ! -e $work/dim-state/dotfiles/idle-dim ]]; then
    pass "dim is a no-op without brightnessctl"
else
    fail "dim ran without brightnessctl"
fi

rm -f "$work/dim-calls" "$work/dim-state/dotfiles/idle-dim"
BRIGHT_CURRENT=10 XDG_STATE_HOME="$work/dim-state" PATH="$work/dim-bin:$PATH" "$DIM" dim
if ! grep -q -- '-s set' "$work/dim-calls" &&
    [[ ! -e $work/dim-state/dotfiles/idle-dim ]]; then
    pass "dim does not brighten a panel that is already darker"
else
    fail "dim raised a 10% panel: $(cat "$work/dim-calls" 2>/dev/null)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
