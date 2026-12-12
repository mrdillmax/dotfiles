#!/usr/bin/env bash
# Validate the personal/ task file layout (docs/agents/task-files.md).
# Checks: the five status folders exist, every task file is named
# NNN-slug.md, its first line is a "# <title>" heading, the NNN ids are
# unique across folders, a meta block stays the file's last block, and
# meta keys follow the canonical order.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PERSONAL="$ROOT/personal"

while (($# > 0)); do
    case "$1" in
        --root) PERSONAL="${2:?}/personal"; shift 2 ;;
        *) printf 'task files: unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done

if [[ ! -d $PERSONAL ]]; then
    printf 'task files: %s not found\n' "$PERSONAL"
    exit 0
fi

STATUSES=(todo doing unverified blocked "done")
META_KEYS='date|commit|files|check|done|notes'
bad=0

# A "---" line whose first non-empty line is a meta key opens a meta block;
# everything after it must then be blank lines, meta keys or indented
# continuations to the end of the file. Blank lines are valid anywhere in
# the block; task-move.sh re-emits the ones that follow a key line as-is
# (task 124). Text after a meta block (hand-appended, or a second block)
# makes task-move.sh miss it and append a duplicate, so it is a violation.
meta_violation() { # $1=path; prints the violation, empty when the file is fine
    awk -v keys="$META_KEYS" '
        BEGIN {
            n = split(keys, karr, "|")
            for (i = 1; i <= n; i++) rank[karr[i]] = i
        }
        { line[NR] = $0 }
        END {
            for (i = 1; i <= NR; i++) {
                if (line[i] != "---") continue
                firstmeta = 0; clean = 1; found = 0; prev = 0; outoforder = 0
                for (j = i + 1; j <= NR; j++) {
                    if (line[j] ~ /^[[:space:]]*$/) continue
                    found = 1
                    if (!firstmeta) firstmeta = (line[j] ~ "^(" keys "):")
                    if (line[j] !~ "^(" keys "):" && line[j] !~ /^[[:space:]]/)
                        clean = 0
                    if (line[j] ~ "^(" keys "):") {
                        key = line[j]
                        sub(/:.*$/, "", key)
                        if (rank[key] < prev) outoforder = 1
                        else prev = rank[key]
                    }
                }
                if (found && firstmeta && !clean) {
                    print "meta block has text after it"
                    exit
                }
                if (found && firstmeta && outoforder) {
                    print "meta keys out of order"
                    exit
                }
            }
        }
    ' "$1"
}

for status in "${STATUSES[@]}"; do
    if [[ ! -d $PERSONAL/$status ]]; then
        printf 'task files: missing folder: %s\n' "$status"
        bad=1
        continue
    fi
    while IFS= read -r f; do
        base="$(basename "$f")"
        if ! [[ $base =~ ^[0-9]{3}-[a-z0-9][a-z0-9-]*\.md$ ]]; then
            printf 'task files: bad name: %s (expected NNN-slug.md)\n' "$base"
            bad=1
        fi
        if ! grep -q '^# .\+' <(head -n1 "$f"); then
            printf 'task files: %s: missing "# <title>" first line\n' "$base"
            bad=1
        fi
        msg="$(meta_violation "$f")"
        if [[ -n $msg ]]; then
            printf 'task files: %s: %s\n' "$base" "$msg"
            bad=1
        fi
    done < <(find "$PERSONAL/$status" -maxdepth 1 -name '*.md' | sort)
done

dupe="$(for status in "${STATUSES[@]}"; do
    find "$PERSONAL/$status" -maxdepth 1 -name '*.md' -printf '%f\n' 2>/dev/null
done | cut -d- -f1 | sort | uniq -d)"
if [[ -n $dupe ]]; then
    printf 'task files: duplicate ids: %s\n' "$(echo "$dupe" | tr '\n' ' ')"
    bad=1
fi

if (( bad )); then
    printf 'task files: fix the layout (docs/agents/task-files.md)\n'
    exit 1
fi
printf 'task files: ok\n'
