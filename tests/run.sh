#!/usr/bin/env bash
# Run the shell test suite.
#
# Every test uses temporary HOME/XDG directories and stub system tools; no live
# configuration, package database or monitor is touched. run.sh additionally
# pins HOME and the XDG state dirs into a throwaway tree for the whole run, so
# a test that forgets its own pin writes there instead of into the live state.
#
# Usage: tests/run.sh [pattern...] [-v|--verbose] [--list]
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

# Suite-wide backstop: tests that build their own temp tree override these,
# `env -i` tests ignore them. XDG_RUNTIME_DIR stays as the session set it: it
# is volatile runtime state, not configuration.
suite_home="$(mktemp -d)"
trap 'rm -rf "$suite_home"' EXIT
export HOME="$suite_home"
export XDG_CONFIG_HOME="$suite_home/.config"
export XDG_STATE_HOME="$suite_home/.local/state"
export XDG_DATA_HOME="$suite_home/.local/share"
export XDG_CACHE_HOME="$suite_home/.cache"

VERBOSE=0
PATTERNS=()
LIST=0

for arg in "$@"; do
    case "$arg" in
        -v|--verbose) VERBOSE=1 ;;
        --list)       LIST=1 ;;
        -h|--help)
            printf 'Usage: tests/run.sh [pattern...] [-v|--verbose] [--list]\n'
            exit 0
            ;;
        -*) printf 'tests/run.sh: unknown option: %s\n' "$arg" >&2; exit 2 ;;
        *) PATTERNS+=("$arg") ;;
    esac
done

shopt -s nullglob
candidates=()
if ((${#PATTERNS[@]} == 0)); then
    candidates=(tests/*.sh)
else
    for pattern in "${PATTERNS[@]}"; do
        for candidate in tests/*"$pattern"*.sh; do
            candidates+=("$candidate")
        done
    done
fi

# Never run this runner itself: tests/*.sh matches tests/run.sh. Overlapping
# patterns may list the same test twice; run each once.
tests=()
declare -A seen=()
for candidate in "${candidates[@]}"; do
    [[ $candidate == tests/run.sh ]] && continue
    [[ -n ${seen[$candidate]:-} ]] && continue
    seen[$candidate]=1
    tests+=("$candidate")
done
unset candidate pattern

match="${PATTERNS[*]:-*}"

if ((LIST)); then
    if ((${#tests[@]} == 0)); then
        printf 'no tests match %s\n' "$match" >&2
        exit 1
    fi
    printf '%s\n' "${tests[@]}"
    exit 0
fi

if ((${#tests[@]} == 0)); then
    printf 'tests/run.sh: no tests match %s\n' "$match" >&2
    exit 1
fi

total_pass=0
total_fail=0
failed=()

for test in "${tests[@]}"; do
    log="$(mktemp)"
    # Capture to a file, not a pipe: a test may leave a short-lived background
    # process that would otherwise keep the command substitution open.
    bash "$test" >"$log" 2>&1
    rc=$?
    output="$(cat -- "$log")"
    rm -f -- "$log"

    if [[ $output =~ ([0-9]+)\ passed,\ ([0-9]+)\ failed ]]; then
        total_pass=$((total_pass + BASH_REMATCH[1]))
        total_fail=$((total_fail + BASH_REMATCH[2]))
    fi

    if ((rc == 0)); then
        printf 'OK   %s\n' "$test"
        ((VERBOSE)) && printf '%s\n' "$output"
    else
        printf 'FAIL %s\n' "$test"
        printf '%s\n' "$output"
        failed+=("$test")
    fi
done

printf '\n%s: %d test file(s), %d passed, %d failed\n' \
    "$(basename "$0")" "${#tests[@]}" "$total_pass" "$total_fail"

if ((${#failed[@]} > 0)); then
    printf 'failed files: %s\n' "${failed[*]}" >&2
    exit 1
fi
exit 0
