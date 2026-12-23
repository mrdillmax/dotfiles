#!/usr/bin/env bash
# Unified update indicator: cache read, daily refresh counts, click command
# and module wiring. pacman/yay/sudo/kitty are stubbed; nothing here touches
# the pacman database, the AUR, the network or a real terminal.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/waybar/.local/bin/waybar-update.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/log" "$work/core" "$work/home"

# Isolation from the host: the script under test sees only the stubs and the
# coreutils below. The host's ~/.local/bin provides this repo's own scripts
# and /usr/bin the real pacman/yay, so an inherited PATH could mask dead
# references (tests/AGENTS.md).
for tool in bash env sed wc mktemp mkdir mv cat date head readlink dirname; do
    ln -s "$(command -v "$tool")" "$work/core/$tool"
done

UPDATE_SUMMARY_CACHE="$work/cache"
XDG_CACHE_HOME="$work/home/.cache"
DOTFILES_UPDATE_CHECK="$work/bin/dotfiles-update-check"
PACMAN_LOG="$work/log/pacman"
YAY_LOG="$work/log/yay"
SUDO_LOG="$work/log/sudo"
KITTY_LOG="$work/log/kitty"
PKILL_LOG="$work/log/pkill"
PACMAN_QU="$work/pacman-qu"
YAY_QUA="$work/yay-qua"
STUB_BEHIND=5
export UPDATE_SUMMARY_CACHE XDG_CACHE_HOME DOTFILES_UPDATE_CHECK
export PACMAN_LOG YAY_LOG SUDO_LOG KITTY_LOG PKILL_LOG PACMAN_QU YAY_QUA STUB_BEHIND

# stubs ---------------------------------------------------------------

cat >"$work/bin/dotfiles-update-check" <<'STUB'
#!/bin/sh
# Answers like dotfiles-update-check.sh --refresh --json; the count comes
# from $STUB_BEHIND at run time.
printf '{"status":"behind","behind":%s,"ahead":0,"local":"x","remote":"y","cached":false}\n' "$STUB_BEHIND"
STUB
cat >"$work/bin/pacman" <<'STUB'
#!/bin/sh
printf 'pacman %s\n' "$*" >>"$PACMAN_LOG"
[ "$1" = -Qu ] || exit 0
[ -r "$PACMAN_QU" ] && cat "$PACMAN_QU"
exit 0
STUB
cat >"$work/bin/yay" <<'STUB'
#!/bin/sh
printf 'yay %s\n' "$*" >>"$YAY_LOG"
[ "$1" = -Qua ] || exit 0
[ -r "$YAY_QUA" ] && cat "$YAY_QUA"
exit 0
STUB
cat >"$work/bin/sudo" <<'STUB'
#!/bin/sh
printf 'sudo %s\n' "$*" >>"$SUDO_LOG"
exit 0
STUB
cat >"$work/bin/kitty" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$KITTY_LOG"
exit 0
STUB
cat >"$work/bin/pkill" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$PKILL_LOG"
exit 0
STUB
chmod +x "$work/bin"/*

run_script() { PATH="$work/bin:$work/core" "$SCRIPT" "$@"; }

seed_counts() {
    local n="$1" out="$2" i
    : >"$out"
    for ((i = 0; i < n; i++)); do
        printf 'pkg%d 1.0-1 -> 2.0-1 [1h]\n' "$i" >>"$out"
    done
}

clear_logs() { rm -f "$PACMAN_LOG" "$YAY_LOG" "$SUDO_LOG" "$KITTY_LOG" "$PKILL_LOG"; }

# cache read ----------------------------------------------------------

printf 'fetched=%s\npacman=2\naur=1\ndotfiles=3\n' "$(date +%s)" >"$UPDATE_SUMMARY_CACHE"
out="$(run_script)"
if [[ $out == *'"class":"updates"'* && $out == *' 6"'* &&
      $out == *'repos: 2'* && $out == *'AUR: 1'* && $out == *'dotfiles: 3 behind'* ]]; then
    pass "the cache counts sum into one badge with a per-source tooltip"
else
    fail "read output: $out"
fi
if [[ ! -e $PACMAN_LOG && ! -e $YAY_LOG && ! -e $SUDO_LOG ]]; then
    pass "reading the cache never calls pacman, yay or sudo"
else
    fail "read mode touched the sources: $(cat "$PACMAN_LOG" "$YAY_LOG" "$SUDO_LOG" 2>/dev/null)"
fi

printf 'fetched=%s\npacman=0\naur=0\ndotfiles=0\n' "$(date +%s)" >"$UPDATE_SUMMARY_CACHE"
clear_logs
out="$(run_script)"
if [[ $out == '{"text": ""}' ]]; then
    pass "zero pending updates hides the module"
else
    fail "zero output: $out"
fi
if [[ ! -e $PKILL_LOG ]]; then
    pass "a fresh cache does not trigger a refresh"
else
    fail "fresh cache pinged waybar: $(cat "$PKILL_LOG")"
fi

# A missing cache hides the module and recounts in the background; the
# refresh pings waybar, so the badge appears on the next read.
STUB_BEHIND=4
seed_counts 2 "$PACMAN_QU"
seed_counts 1 "$YAY_QUA"
rm -f "$UPDATE_SUMMARY_CACHE"
clear_logs
out="$(run_script)"
if [[ $out == '{"text": ""}' ]]; then
    pass "a missing cache hides the module until the refresh lands"
else
    fail "missing-cache output: $out"
fi
for _ in {1..100}; do
    [[ -s $UPDATE_SUMMARY_CACHE && -s $PKILL_LOG ]] && break
    sleep 0.05
done
cache="$(cat "$UPDATE_SUMMARY_CACHE" 2>/dev/null)"
if grep -q '^pacman=2$' <<<"$cache" && grep -q '^aur=1$' <<<"$cache" &&
    grep -q '^dotfiles=4$' <<<"$cache" && grep -q '^fetched=[0-9]' <<<"$cache"; then
    pass "a missing cache triggers a background recount of every source"
else
    fail "background cache: $cache"
fi
if [[ ! -e $SUDO_LOG ]] && grep -q -- '-Qu' "$PACMAN_LOG" 2>/dev/null &&
    grep -q -- '-Qua' "$YAY_LOG" 2>/dev/null; then
    pass "the recount counts repos and AUR without sudo"
else
    fail "recount calls: $(cat "$SUDO_LOG" "$PACMAN_LOG" "$YAY_LOG" 2>/dev/null)"
fi
if grep -q -- 'RTMIN+9' "$PKILL_LOG" 2>/dev/null; then
    pass "the refresh pings waybar"
else
    fail "no waybar ping: $(cat "$PKILL_LOG" 2>/dev/null)"
fi

# A cache older than the 6h self-heal threshold recounts in the background
# even when the counts are zero: the badge must not freeze on stale data.
printf 'fetched=%s\npacman=0\naur=0\ndotfiles=0\n' "$(( $(date +%s) - 90000 ))" >"$UPDATE_SUMMARY_CACHE"
clear_logs
out="$(run_script)"
if [[ $out == '{"text": ""}' ]]; then
    pass "a stale cache with zero counts still hides the module"
else
    fail "stale-cache output: $out"
fi
for _ in {1..100}; do
    [[ -s $PKILL_LOG ]] && break
    sleep 0.05
done
if grep -q -- 'RTMIN+9' "$PKILL_LOG" 2>/dev/null; then
    pass "a 25h-old cache triggers a background recount"
else
    fail "stale cache did not recount: $(cat "$PKILL_LOG" 2>/dev/null)"
fi

# refresh -------------------------------------------------------------

seed_counts 2 "$PACMAN_QU"
seed_counts 1 "$YAY_QUA"
STUB_BEHIND=5
rm -f "$UPDATE_SUMMARY_CACHE"
clear_logs
out="$(run_script --refresh)"
if [[ $out == 'pending updates: 2 repo, 1 AUR, 5 dotfiles behind' ]]; then
    pass "the refresh reports the summed counts"
else
    fail "refresh output: $out"
fi
cache="$(cat "$UPDATE_SUMMARY_CACHE" 2>/dev/null)"
if grep -q '^pacman=2$' <<<"$cache" && grep -q '^aur=1$' <<<"$cache" &&
    grep -q '^dotfiles=5$' <<<"$cache"; then
    pass "the refresh writes every source into the cache"
else
    fail "refresh cache: $cache"
fi
if [[ ! -e $SUDO_LOG ]]; then
    pass "the refresh never calls sudo"
else
    fail "refresh called sudo: $(cat "$SUDO_LOG")"
fi

# Without an AUR helper there is nothing to count.
mv "$work/bin/yay" "$work/yay.hidden"
rm -f "$UPDATE_SUMMARY_CACHE"
run_script --refresh >/dev/null 2>&1
cache="$(cat "$UPDATE_SUMMARY_CACHE" 2>/dev/null)"
if grep -q '^aur=0$' <<<"$cache"; then
    pass "without an AUR helper the AUR count stays 0"
else
    fail "no-helper cache: $cache"
fi
mv "$work/yay.hidden" "$work/bin/yay"

# click ---------------------------------------------------------------

rm -f "$KITTY_LOG"
run_script --click >/dev/null 2>&1
klog="$(cat "$KITTY_LOG" 2>/dev/null)"
quoted_root="$(printf '%q' "$ROOT")"
if grep -qF -- '--class dotfiles-control-center' <<<"$klog" &&
    [[ $klog != *--hold* ]] &&
    grep -qF -- 'read -rsn1' <<<"$klog" &&
    grep -qF -- "git -C $quoted_root pull --ff-only" <<<"$klog" &&
    grep -qF -- 'hkps://keyserver.ubuntu.com' <<<"$klog" &&
    grep -qF -- '-Syu' <<<"$klog" &&
    grep -qF -- '--refresh' <<<"$klog"; then
    pass "the click opens one terminal that pulls the repo, updates with yay, recounts and waits for a key"
else
    fail "click command: $klog"
fi

# A script outside the repo (a copied file) has no repo root to pull.
cp "$SCRIPT" "$work/bin/waybar-update-copy"
rm -f "$KITTY_LOG"
PATH="$work/bin:$work/core" "$work/bin/waybar-update-copy" --click >/dev/null 2>&1
klog="$(cat "$KITTY_LOG" 2>/dev/null)"
if [[ $klog != *'pull --ff-only'* ]] && grep -qF -- '-Syu' <<<"$klog"; then
    pass "a script outside the repo still updates the system on click"
else
    fail "copy click command: $klog"
fi
rm -f "$work/bin/waybar-update-copy"

# Without an AUR helper the click falls back to sudo pacman.
mv "$work/bin/yay" "$work/yay.hidden"
rm -f "$KITTY_LOG"
run_script --click >/dev/null 2>&1
klog="$(cat "$KITTY_LOG" 2>/dev/null)"
if grep -qF -- 'sudo pacman -Syu' <<<"$klog"; then
    pass "the click falls back to sudo pacman without an AUR helper"
else
    fail "no-helper click command: $klog"
fi
mv "$work/yay.hidden" "$work/bin/yay"

# paru wins over yay, like the control center's update page.
printf '#!/bin/sh\nexit 0\n' >"$work/bin/paru"
chmod +x "$work/bin/paru"
rm -f "$KITTY_LOG"
run_script --click >/dev/null 2>&1
klog="$(cat "$KITTY_LOG" 2>/dev/null)"
if grep -qF -- 'paru -Syu' <<<"$klog" && [[ $klog != *'sudo pacman'* ]]; then
    pass "the click prefers paru over yay"
else
    fail "paru click command: $klog"
fi
rm -f "$work/bin/paru"

# wiring --------------------------------------------------------------

CONFIG="$ROOT/modules/waybar/.config/waybar/config.jsonc"
config_json="$(sed -E 's#^[[:space:]]*//.*$##' "$CONFIG")"
if jq -e '."custom/update".exec | endswith("waybar-update.sh")' >/dev/null <<<"$config_json" &&
    jq -e '."custom/update"."on-click" | endswith("--click")' >/dev/null <<<"$config_json" &&
    jq -e '."custom/update".signal == 9' >/dev/null <<<"$config_json" &&
    jq -e '."custom/update"."hide-empty-text" == true' >/dev/null <<<"$config_json"; then
    pass "the Waybar module runs the unified script and clicks it"
else
    fail "the Waybar custom/update wiring is wrong"
fi

STYLE="$ROOT/modules/waybar/.config/waybar/style.css"
if grep -q '#custom-update.updates' "$STYLE" && ! grep -q '#custom-update.behind' "$STYLE"; then
    pass "the badge style follows the updates class"
else
    fail "style.css still targets the old class"
fi

CONF="$ROOT/modules/waybar/module.conf"
UNIT_DIR="$ROOT/modules/waybar/.config/systemd/user"
if grep -q 'SERVICES=(waybar-update-refresh.timer)' "$CONF" &&
    grep -q 'ExecStart=%h/.local/bin/waybar-update.sh --refresh' "$UNIT_DIR/waybar-update-refresh.service" &&
    grep -q 'Type=oneshot' "$UNIT_DIR/waybar-update-refresh.service" &&
    grep -q 'OnCalendar=daily' "$UNIT_DIR/waybar-update-refresh.timer" &&
    grep -q 'Persistent=true' "$UNIT_DIR/waybar-update-refresh.timer" &&
    grep -q 'WantedBy=timers.target' "$UNIT_DIR/waybar-update-refresh.timer"; then
    pass "the daily timer service is registered and wired to the script"
else
    fail "the timer units or module.conf are not wired"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
