#!/usr/bin/env bash
# Gamemode: OPTIONS/GAMEMODE_LUA consistency plus the runtime on/off/toggle
# state machine against a stubbed hyprctl.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/gamemode/.local/bin/gamemode.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# Extract OPTIONS array elements (lines between OPTIONS=( and ))
options_raw="$(sed -n '/^OPTIONS=(/,/^)/p' "$SCRIPT")"
options=()
while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z $line || $line == \)* || $line == OPTIONS=* ]] && continue
    options+=("$line")
done <<<"$options_raw"

# Extract GAMEMODE_LUA array elements
lua_raw="$(sed -n '/^GAMEMODE_LUA=(/,/^)/p' "$SCRIPT")"
lua=()
while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z $line || $line == \)* || $line == GAMEMODE_LUA=* ]] && continue
    lua+=("$line")
done <<<"$lua_raw"

# Check 1: same number of entries
if ((${#options[@]} == ${#lua[@]})); then
    pass "OPTIONS and GAMEMODE_LUA have the same count (${#options[@]})"
else
    fail "OPTIONS has ${#options[@]} entries, GAMEMODE_LUA has ${#lua[@]}"
fi

# Check 2: every OPTIONS key matches a GAMEMODE_LUA prefix
for opt in "${options[@]}"; do
    found=0
    for entry in "${lua[@]}"; do
        key="${entry%%=*}"
        if [[ "$opt" == "$key" ]]; then
            found=1
            break
        fi
    done
    if ((found)); then
        pass "OPTIONS[$opt] has matching GAMEMODE_LUA entry"
    else
        fail "OPTIONS[$opt] has no matching GAMEMODE_LUA entry"
    fi
done

# Check 3: every GAMEMODE_LUA key has an OPTIONS entry
for entry in "${lua[@]}"; do
    key="${entry%%=*}"
    found=0
    for opt in "${options[@]}"; do
        if [[ "$key" == "$opt" ]]; then
            found=1
            break
        fi
    done
    if ((found)); then
        pass "GAMEMODE_LUA[$key] has matching OPTIONS entry"
    else
        fail "GAMEMODE_LUA[$key] has no matching OPTIONS entry"
    fi
done

# --- behavior: run gamemode.sh against a stubbed hyprctl -------------------

GM="$SCRIPT"
gm_work="$(mktemp -d)"
trap 'rm -rf "$gm_work"' EXIT

gm_home="$gm_work/home"
gm_state="$gm_work/state"
mkdir -p "$gm_home" "$gm_state" "$gm_work/bin"

# hyprctl stub: getoption answers in the real two-line Hyprland format
# ("int: N" plus "set: ..."); eval calls are logged one per line.
# decoration:active_opacity answers 0.9 on the first capture and 0.1 on later
# ones, simulating the value gamemode itself set: a capture-once regression
# rewrites the state with 0.1 and the "second on" check goes red.
# HYPRCTL_ANIM=0 answers animations:enabled off, the live state while
# gamemode is really on (the default answers the config value, on).
cat >"$gm_work/bin/hyprctl" <<'HYPRCTL'
#!/bin/sh
[ "$1" = getoption ] || { [ "$1" = eval ] && printf '%s\n' "$2" >>"$HYPRCTL_EVAL_LOG"; exit 0; }
case "$2" in
    animations:enabled)
        if [ "${HYPRCTL_ANIM:-1}" = 0 ]; then
            printf 'int: 0\nset: false\n'
        else
            printf 'int: 1\nset: true\n'
        fi ;;
    decoration:blur:enabled|decoration:shadow:enabled)
        printf 'int: 1\nset: true\n' ;;
    decoration:rounding)
        printf 'int: 4\nset: 4\n' ;;
    decoration:active_opacity)
        n=$(( $(cat "$HYPRCTL_OPACITY_N" 2>/dev/null || echo 0) + 1 ))
        printf '%s\n' "$n" >"$HYPRCTL_OPACITY_N"
        if [ "$n" -gt 1 ]; then
            printf 'float: 0.1\nset: 0.1\n'
        else
            printf 'float: 0.9\nset: 0.9\n'
        fi ;;
    decoration:inactive_opacity)
        printf 'float: 1\nset: 1\n' ;;
    *)
        printf 'no such option\n' ;;
esac
HYPRCTL
chmod +x "$gm_work/bin/hyprctl"

HYPRCTL_EVAL_LOG="$gm_work/eval.log"
HYPRCTL_OPACITY_N="$gm_work/opacity.n"
export HYPRCTL_EVAL_LOG HYPRCTL_OPACITY_N
export PATH="$gm_work/bin:$PATH"
export HOME="$gm_home" XDG_STATE_HOME="$gm_state"
export HYPRLAND_INSTANCE_SIGNATURE=fake-session

gm_state_file="$gm_state/dotfiles/gamemode.conf"
gm_eval_log() { cat "$HYPRCTL_EVAL_LOG" 2>/dev/null; }
gm_reset() { rm -f "$HYPRCTL_EVAL_LOG"; }

# The three environment variables are exported above; every call below just
# runs "$GM".

# status without state
out="$("$GM" status)"
if grep -q '^gamemode: disabled' <<<"$out"; then
    pass "status reports disabled without a state file"
else
    fail "status without state: $out"
fi

# on: captures the originals, applies the Lua literals, writes the state file
gm_reset
if "$GM" on >"$gm_work/gm.out" 2>&1; then
    log="$(gm_eval_log)"
    if [[ -f $gm_state_file ]] &&
        grep -qF 'hl.config({ animations = { enabled = false } })' <<<"$log" &&
        grep -qF 'hl.config({ decoration = { blur = { enabled = false } } })' <<<"$log" &&
        grep -qF 'hl.config({ decoration = { rounding = 0 } })' <<<"$log" &&
        grep -qF 'active_opacity = 1.0' <<<"$log"; then
        pass "on captures, writes state and applies the Lua literals"
    else
        fail "on did not apply the expected eval calls: $log"
    fi
else
    fail "on exited non-zero: $(cat "$gm_work/gm.out")"
fi
captured="$(grep -c $'\t' "$gm_state_file" 2>/dev/null || true)"
if [[ $captured == 6 ]]; then
    pass "the state file records all six captured values"
else
    fail "state file has $captured value lines, expected 6"
fi

# on again: the stub now answers 0.1 for active_opacity (the value gamemode
# itself set); capture-once must keep the first capture (0.9) in the state.
gm_reset
"$GM" on >"$gm_work/gm.out" 2>&1
if grep -q 'already captured' "$gm_work/gm.out" &&
    grep -q '^decoration:active_opacity	float:0.9' "$gm_state_file"; then
    pass "a second on keeps the original captured values"
else
    fail "second on overwrote the state: $(grep active_opacity "$gm_state_file")"
fi

# off: restores the captured originals and removes the state file
gm_reset
if "$GM" off >"$gm_work/gm.out" 2>&1; then
    log="$(gm_eval_log)"
    if [[ ! -e $gm_state_file ]] &&
        grep -qF 'hl.config({ animations = { enabled = 1 } })' <<<"$log" &&
        grep -qF 'rounding = 4' <<<"$log" &&
        grep -qF 'active_opacity = 0.9' <<<"$log"; then
        pass "off restores the captured values and clears the state"
    else
        fail "off did not restore: $log"
    fi
else
    fail "off exited non-zero: $(cat "$gm_work/gm.out")"
fi

# off without state is a no-op
gm_reset
out="$("$GM" off 2>&1)"
if [[ -z $(gm_eval_log) ]] && grep -q 'not enabled' <<<"$out"; then
    pass "off without state does nothing"
else
    fail "off without state: $out / $(gm_eval_log)"
fi

# toggle turns the mode on
gm_reset
if "$GM" toggle >"$gm_work/gm.out" 2>&1 &&
    [[ -f $gm_state_file ]]; then
    pass "toggle enables gamemode from a clean state"
else
    fail "toggle: $(cat "$gm_work/gm.out")"
fi

# status shows the captured values while the live options carry the mode
# (the stub answers the config value, on, unless HYPRCTL_ANIM=0 says the
# gamemode value the mode itself set).
out="$(HYPRCTL_ANIM=0 "$GM" status)"
if grep -q '^gamemode: enabled' <<<"$out" &&
    grep -q 'animations:enabled' <<<"$out"; then
    pass "status lists the captured values while the mode is live-on"
else
    fail "live status: $out"
fi
"$GM" off >/dev/null 2>&1

# desync: `hyprctl reload` (or a restart) reset the options to their config
# values while the state file survived. One toggle must enable gamemode —
# a file-only check takes the disable path first (restores values already in
# effect, no visible change) and needs a second press. The stale capture is
# kept (0.7 marker), not re-captured with the stub's 0.9 (capture-once).
printf '# stale capture\nanimations:enabled\tint:1\ndecoration:active_opacity\tfloat:0.7\n' \
    >"$gm_state_file"
gm_reset
if "$GM" toggle >"$gm_work/gm.out" 2>&1; then
    log="$(gm_eval_log)"
    if grep -q 'gamemode enabled' "$gm_work/gm.out" &&
        grep -qF 'hl.config({ animations = { enabled = false } })' <<<"$log" &&
        [[ -f $gm_state_file ]] &&
        grep -q '^decoration:active_opacity	float:0.7' "$gm_state_file"; then
        pass "one toggle from a desynced state enables and keeps the capture"
    else
        fail "desync toggle: out=$(cat "$gm_work/gm.out") state=$(cat "$gm_state_file" 2>/dev/null) log=$log"
    fi
else
    fail "desync toggle exited non-zero: $(cat "$gm_work/gm.out")"
fi
"$GM" off >/dev/null 2>&1

# truly on (state file plus live animations off): one toggle disables and
# restores the captured values — the live check must not break the off path.
printf '# capture\nanimations:enabled\tint:1\ndecoration:rounding\tint:4\n' \
    >"$gm_state_file"
gm_reset
if HYPRCTL_ANIM=0 "$GM" toggle >"$gm_work/gm.out" 2>&1; then
    log="$(gm_eval_log)"
    if grep -q 'gamemode disabled' "$gm_work/gm.out" &&
        grep -qF 'hl.config({ animations = { enabled = 1 } })' <<<"$log" &&
        grep -qF 'hl.config({ decoration = { rounding = 4 } })' <<<"$log" &&
        [[ ! -e $gm_state_file ]]; then
        pass "toggle disables when the live options carry the gamemode values"
    else
        fail "truly-on toggle: out=$(cat "$gm_work/gm.out") log=$log"
    fi
else
    fail "truly-on toggle exited non-zero: $(cat "$gm_work/gm.out")"
fi

# status reflects the live state (task 184): a surviving state file must not
# claim the mode runs after a reload reset the options; the stale file gets
# its own wording instead.
printf '# stale capture\nanimations:enabled\tint:1\n' >"$gm_state_file"
out="$("$GM" status)"
if grep -q '^gamemode: disabled' <<<"$out" &&
    grep -q 'stale' <<<"$out"; then
    pass "status reports disabled while the state file is stale"
else
    fail "stale status: $out"
fi
out="$(HYPRCTL_ANIM=0 "$GM" status)"
if grep -q '^gamemode: enabled' <<<"$out"; then
    pass "status reports enabled while the options carry the mode"
else
    fail "live status after stale: $out"
fi
rm -f "$gm_state_file"

# is-on: exit status for the control center — state file plus the live
# options, the same condition the toggle disables against.
printf '# capture\nanimations:enabled\tint:1\n' >"$gm_state_file"
if HYPRCTL_ANIM=0 "$GM" is-on >/dev/null 2>&1; then
    pass "is-on exits 0 while the options carry the mode"
else
    fail "is-on failed while the mode is live-on"
fi
if "$GM" is-on >/dev/null 2>&1; then
    fail "is-on exited 0 after a reload reset the options"
else
    pass "is-on exits 1 after a reload reset the options"
fi
rm -f "$gm_state_file"
if "$GM" is-on >/dev/null 2>&1; then
    fail "is-on exited 0 without a state file"
else
    pass "is-on exits 1 without a state file"
fi

# --dry-run changes nothing
gm_reset
out="$("$GM" on --dry-run 2>&1)"
if [[ ! -e $gm_state_file ]] && [[ -z $(gm_eval_log) ]] &&
    grep -q '\[dry-run\]' <<<"$out"; then
    pass "--dry-run prints the plan and changes nothing"
else
    fail "--dry-run leaked changes: state=$([[ -e $gm_state_file ]] && echo yes) eval=$(gm_eval_log)"
fi

# session guards
out="$(env -u HYPRLAND_INSTANCE_SIGNATURE "$GM" on 2>&1)"
rc=$?
if ((rc == 1)) && grep -q 'not inside a Hyprland session' <<<"$out"; then
    pass "on refuses outside a Hyprland session"
else
    fail "missing-session guard: rc=$rc out=$out"
fi
mkdir -p "$gm_work/bin-only-bash"
ln -sf "$(command -v bash)" "$gm_work/bin-only-bash/bash"
out="$(env -i HOME="$gm_home" XDG_STATE_HOME="$gm_state" \
    HYPRLAND_INSTANCE_SIGNATURE=fake-session \
    PATH="$gm_work/bin-only-bash" "$GM" on 2>&1)"
rc=$?
if ((rc == 1)) && grep -q 'hyprctl is not installed' <<<"$out"; then
    pass "on refuses without hyprctl"
else
    fail "missing-hyprctl guard: rc=$rc out=$out"
fi

# a corrupt stored value aborts instead of applying garbage
printf '# comment\nanimations:enabled\tbool:maybe\n' >"$gm_state_file"
gm_reset
out="$("$GM" off 2>&1)"
rc=$?
if ((rc == 1)) && grep -q 'invalid stored value' <<<"$out" &&
    [[ -z $(gm_eval_log) ]]; then
    pass "off refuses a corrupt stored value"
else
    fail "corrupt state guard: rc=$rc out=$out eval=$(gm_eval_log)"
fi
rm -f "$gm_state_file"

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
