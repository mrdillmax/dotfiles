#!/usr/bin/env bash
# Validate task entry format in personal/progress.md.
# Every ## heading must have a status marker: [ ], [~], or [x].
set -euo pipefail

PROGRESS="personal/progress.md"

if [[ ! -f "$PROGRESS" ]]; then
    printf 'progress: %s not found\n' "$PROGRESS"
    exit 0
fi

bad=0
while IFS= read -r line; do
    if ! [[ "$line" =~ ^##\ \[([~x]|[[:space:]])\]\  ]]; then
        printf 'progress: missing status marker: %s\n' "$line"
        bad=1
    fi
done < <(grep '^## ' "$PROGRESS")

if (( bad )); then
    printf 'progress: fix headings — every ## must have [ ], [~], or [x]\n'
    exit 1
fi
printf 'progress: ok\n'
