#!/usr/bin/env bash
# Validate the personal/ task file layout (docs/task-files.md).
# Checks: the five status folders exist, every task file is named
# NNN-slug.md, its first line is a "# <title>" heading, and the NNN ids
# are unique across folders.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PERSONAL="$ROOT/personal"

if [[ ! -d $PERSONAL ]]; then
    printf 'task files: %s not found\n' "$PERSONAL"
    exit 0
fi

STATUSES=(todo doing unverified blocked "done")
bad=0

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
    printf 'task files: fix the layout (docs/task-files.md)\n'
    exit 1
fi
printf 'task files: ok\n'
