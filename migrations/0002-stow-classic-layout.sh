#!/usr/bin/env bash
# stow classic layout — STATE_FILE sources move to modules/<name>/
set -euo pipefail
: "${DOTFILES_DIR:?DOTFILES_DIR is not set}"
# shellcheck source=/dev/null
source "$DOTFILES_DIR/lib/common.sh"

state="${STATE_FILE:-${STATE_DIR:?}/managed.tsv}"
[[ -r $state ]] || exit 0

# The package root moved up one level: sources that point into a
# modules/<name>/home/ tree lose the /home segment. Only the source column
# (field 3) is rewritten and only for this repository; target, digest and
# original columns stay. The match is anchored to the first path segment
# (the module name), so a new-layout path that happens to contain a home/
# directory below the module is never touched. Idempotent: after the
# rewrite no row matches.
prefix="$DOTFILES_DIR/modules/"
if ! awk -F'\t' -v p="$prefix" '
        {
            if (NF >= 3 && index($3, p) == 1) {
                rest = substr($3, length(p) + 1)
                slash = index(rest, "/")
                if (slash > 1 && substr(rest, slash + 1, 5) == "home/") found = 1
            }
        }
        END { exit !found }
    ' "$state"; then
    exit 0
fi

mode="$(stat -c %a "$state" 2>/dev/null || true)"
tmp="$(mktemp "$state.XXXXXX")"
awk -F'\t' -v OFS='\t' -v p="$prefix" '
    {
        if (NF >= 3 && index($3, p) == 1) {
            rest = substr($3, length(p) + 1)   # <name>/home/<rel>
            slash = index(rest, "/")           # first slash ends the name
            if (slash > 1 && substr(rest, slash + 1, 5) == "home/") {
                $3 = p substr(rest, 1, slash - 1) "/" substr(rest, slash + 6)
            }
        }
        print
    }
' "$state" >"$tmp"

backup_path "$state"
mv -f -- "$tmp" "$state"
state_file_permissions "$state" "$mode"
