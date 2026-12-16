# shellcheck shell=bash
# Diagnostic output helpers shared by scripts/audit.sh, scripts/doctor.sh and
# scripts/dns-check.sh. Source after lib/common.sh (the colors come from there).
#
# The three scripts keep thin level-printing wrappers of their own: their
# output formats differ (doctor pads levels to 7 columns and records every
# result for its JSON and gum-table modes, audit prints unpadded, dns-check
# pads to 5). Everything identical across them lives here.
[[ -n ${_DOTFILES_DIAG:-} ]] && return 0
_DOTFILES_DIAG=1

# Machine-readable mode gates. A script that emits JSON sets DIAG_JSON=1;
# one that ends in a gum table sets DIAG_GUM=1. section and diag_record
# print nothing while either gate is set; note prints under DIAG_GUM (the
# table replaces only result lines) and goes quiet under DIAG_JSON, where
# it would corrupt the JSON stream. audit leaves both gates at 0.
: "${DIAG_JSON:=0}"
: "${DIAG_GUM:=0}"

# Records every result into these arrays while DIAG_ARRAYS=1 (doctor's JSON
# and table output read them back at the end).
: "${DIAG_ARRAYS:=0}"
R_LEVEL=()
R_AREA=()
R_CHECK=()

# Section set by section(); recorded with each result while DIAG_ARRAYS=1.
DIAG_SECTION="General"

has() { command -v "$1" >/dev/null 2>&1; }

section() {
    DIAG_SECTION="$1"
    (( DIAG_JSON || DIAG_GUM )) && return 0
    printf '\n%s== %s ==%s\n' "$C_BOLD" "$1" "$C_RESET"
}

note() {
    (( DIAG_JSON )) && return 0
    printf '%snote%s %s\n' "$C_BLUE" "$C_RESET" "$*"
}

# diag_record LEVEL MESSAGE [WIDTH]
# Counts the result in the same-named counter variable (PASS/WARN/FAIL in
# audit.sh, OK/WARN/FAIL/SKIPPED in doctor.sh), records it into the DIAG
# arrays while DIAG_ARRAYS=1, and prints a colored level line unless a
# machine-readable mode gates it. WIDTH pads the level to that many columns
# (doctor: 7); without it the level prints unpadded (audit).
#
# The level doubles as the counter's variable name; under `set -u` a level
# without a matching counter fails loudly at the call site (unbound
# variable), so the contract cannot break silently.
diag_record() {
    local level="$1" message="$2" width="${3:-0}" color=""
    local -n diag_counter="$level"
    ((diag_counter += 1))

    if (( DIAG_ARRAYS )); then
        R_LEVEL+=("$level")
        R_AREA+=("$DIAG_SECTION")
        R_CHECK+=("$message")
    fi

    (( DIAG_JSON || DIAG_GUM )) && return 0

    case "$level" in
        OK|PASS) color="$C_GREEN" ;;
        WARN)    color="$C_YELLOW" ;;
        FAIL)    color="$C_RED" ;;
        SKIPPED) color="$C_DIM" ;;
    esac
    if (( width > 0 )); then
        printf '%s%-*s%s %s\n' "$color" "$width" "$level" "$C_RESET" "$message"
    else
        printf '%s%s%s %s\n' "$color" "$level" "$C_RESET" "$message"
    fi
}

# JSON and CSV escaping for the machine-readable output modes. json_escape
# covers the control characters a check message can carry; dns-check keeps
# its own simpler printer but shares this escaping.
json_escape() {
    local json_value="$1"
    json_value="${json_value//\\/\\\\}"
    json_value="${json_value//\"/\\\"}"
    json_value="${json_value//$'\n'/\\n}"
    json_value="${json_value//$'\t'/\\t}"
    json_value="${json_value//$'\r'/\\r}"
    printf '%s' "$json_value"
}

csv_escape() {
    local csv_value="$1"
    csv_value="${csv_value//\"/\"\"}"
    printf '"%s"' "$csv_value"
}
