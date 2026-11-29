#!/usr/bin/env bash
# Verify gamemode.sh OPTIONS and GAMEMODE_LUA stay in sync.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/gamemode/home/.local/bin/gamemode.sh"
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

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
