#!/usr/bin/env bash
# Unified update indicator: pacman repos + AUR + dotfiles commits behind.
#
# The daily timer (waybar-update-refresh.timer, this module) runs --refresh:
# it recounts every source, writes the cache and pings waybar. The default
# read below only reads that cache, so waybar starts instantly; --click opens
# one terminal that pulls the repo and updates the system.
#
# Usage: waybar-update.sh [--refresh|--click]
set -uo pipefail

CHECK="${DOTFILES_UPDATE_CHECK:-}"
CACHE="${UPDATE_SUMMARY_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/update-summary}"
# A cache older than the Waybar refresh interval means the timer missed it;
# the read then refreshes in the background so the indicator stays honest.
CACHE_MAX_AGE="${UPDATE_CACHE_MAX_AGE:-21600}"

SELF="${BASH_SOURCE[0]}"
SELF_REAL="$(readlink -f -- "$SELF" 2>/dev/null || true)"

# dotfiles-update-check.sh ships next to this script in ~/.local/bin; inside
# the repo tree the modules live apart, so fall back to a PATH lookup. Tests
# override DOTFILES_UPDATE_CHECK.
if [[ -z $CHECK ]]; then
    if [[ -x $(dirname -- "$SELF")/dotfiles-update-check.sh ]]; then
        CHECK="$(dirname -- "$SELF")/dotfiles-update-check.sh"
    else
        CHECK="dotfiles-update-check.sh"
    fi
fi

# Repo root through the stow symlink chain (modules/AGENTS.md: layout-bound
# paths): <repo>/modules/waybar/.local/bin is four levels up. Empty when the
# script does not live in the repo (a copied file): --click then only updates
# the system.
REPO_ROOT=""
if [[ -n $SELF_REAL ]]; then
    candidate="$(cd "$(dirname -- "$SELF_REAL")/../../../.." 2>/dev/null && pwd || true)"
    if [[ -n $candidate && -e $candidate/.git ]]; then
        REPO_ROOT="$candidate"
    fi
fi

# yay 13 ignores --pgpfetch and imports missing keys from gpg's default
# keyserver; some build keys are not served there. Mirrors
# dotfiles-control-center's AUR_GPG_FLAGS.
AUR_GPG_FLAGS=(--gpgflags "--keyserver hkps://keyserver.ubuntu.com --keyserver hkps://pgp.surf.nl")

do_refresh() {
    # No sudo here: counting needs no privileges and a user service cannot
    # type a password; the repo count follows the last synced pacman DB.

    local repo=0 aur=0 dotfiles=0 json behind tmp
    repo="$(pacman -Qu 2>/dev/null | wc -l)"
    # yay -Qua lists AUR upgrades only (pacman -Qu stays repo-only). Without
    # an AUR helper there is nothing to count.
    if command -v yay >/dev/null 2>&1; then
        aur="$(yay -Qua 2>/dev/null | wc -l)"
    fi
    json="$("$CHECK" --refresh --json 2>/dev/null || true)"
    behind="$(sed -nE 's/.*"behind":([0-9]+).*/\1/p' <<<"$json" | head -n1)"
    [[ $behind =~ ^[0-9]+$ ]] && dotfiles="$behind"

    mkdir -p -- "$(dirname -- "$CACHE")" || return 1
    tmp="$(mktemp -- "$CACHE.XXXXXX")" || return 1
    {
        printf 'fetched=%s\n' "$(date +%s)"
        printf 'pacman=%s\n' "$repo"
        printf 'aur=%s\n' "$aur"
        printf 'dotfiles=%s\n' "$dotfiles"
    } >"$tmp"
    mv -f -- "$tmp" "$CACHE"
    printf 'pending updates: %s repo, %s AUR, %s dotfiles behind\n' \
        "$repo" "$aur" "$dotfiles"
    pkill -RTMIN+9 waybar 2>/dev/null || true
}

do_click() {
    # One terminal, two steps in order: pull the repo, then update the system
    # and AUR. Mirrors dotfiles-control-center's update_page: yay with the
    # GPG keyserver flags, paru without, sudo pacman when no AUR helper. The
    # recount at the end drops the badge (it pings waybar itself).
    local cmd=""
    if [[ -n $REPO_ROOT ]]; then
        cmd+="git -C $(printf '%q' "$REPO_ROOT") pull --ff-only; "
    fi
    if command -v paru >/dev/null 2>&1; then
        cmd+="paru -Syu"
    elif command -v yay >/dev/null 2>&1; then
        cmd+="yay $(printf '%q ' "${AUR_GPG_FLAGS[@]}")-Syu"
    else
        cmd+="sudo pacman -Syu"
    fi
    cmd+="; $(printf '%q' "$SELF") --refresh"
    # --hold would drop back to the user shell, where an interactive fish
    # covers the output with fastfetch. Hold the window on the update output
    # until a key closes it, as dotfiles-control-center's run_terminal does.
    cmd+="; rc=\$?; printf '\\n[exit %s] Press any key to close.' \"\$rc\"; read -rsn1"
    exec kitty --class dotfiles-control-center -e bash -lc "$cmd"
}

do_read() {
    local repo=0 aur=0 dotfiles=0 fetched=0 total key value now
    if [[ -r $CACHE ]]; then
        while IFS='=' read -r key value; do
            case "$key" in
                pacman)   [[ $value =~ ^[0-9]+$ ]] && repo="$value" ;;
                aur)      [[ $value =~ ^[0-9]+$ ]] && aur="$value" ;;
                dotfiles) [[ $value =~ ^[0-9]+$ ]] && dotfiles="$value" ;;
                fetched)  [[ $value =~ ^[0-9]+$ ]] && fetched="$value" ;;
            esac
        done <"$CACHE"
    fi

    # Missing or very old cache: refresh once in the background, hidden for
    # now. The refresh pings waybar, so the badge appears on the next read.
    now="$(date +%s)"
    if ((now - fetched > CACHE_MAX_AGE)); then
        ( "$SELF" --refresh </dev/null >/dev/null 2>&1 ) &
    fi

    total=$((repo + aur + dotfiles))
    if ((total > 0)); then
        printf '{"text":"\uf021 %d","alt":"updates","tooltip":"Pending updates:\\n  repos: %d\\n  AUR: %d\\n  dotfiles: %d behind\\nClick: pull the repo, then update the system.","class":"updates"}\n' \
            "$total" "$repo" "$aur" "$dotfiles"
    else
        printf '{"text": ""}\n'
    fi
}

case "${1:-}" in
    --refresh) do_refresh ;;
    --click) do_click ;;
    "") do_read ;;
    *)
        printf 'unknown option: %s\n' "$1" >&2
        exit 2
        ;;
esac
