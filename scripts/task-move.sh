#!/usr/bin/env bash
# Move the first [~] task block from progress.md into unverified.md or
# done.md, in the target file's format (docs/task-files.md).
#
# Usage:
#   task-move.sh unverified --title <t> --commit <hash> --files <paths>
#                            --check <text> [--notes <text>]
#   task-move.sh done --title <t> --commit <hash> --files <paths>
#                     --summary <text>
#
# File locations default to personal/; the flags exist for the test suite.
# Refuses (exit 1, changes nothing) when the input is ambiguous: no [~]
# block, more than one [~] block, or the title already exists in the target.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROGRESS="$ROOT/personal/progress.md"
UNVERIFIED="$ROOT/personal/unverified.md"
DONE="$ROOT/personal/done.md"

target=""
title=""
commit=""
files=""
check=""
summary=""
notes=""

die() { printf 'task-move: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
Usage: task-move.sh unverified --title <t> --commit <hash> --files <paths>
                    --check <text> [--notes <text>]
       task-move.sh done --title <t> --commit <hash> --files <paths>
                 --summary <text>

Moves the first [~] task block from personal/progress.md into
personal/unverified.md or personal/done.md (docs/task-files.md formats).
Refuses without changes when the input is ambiguous.
EOF
    exit 2
}

if (($# == 0)); then usage; fi
case "$1" in
    unverified|done) target="$1"; shift ;;
    -h|--help) usage ;;
    *) die "unknown target: $1 (expected unverified or done)" ;;
esac

while (($# > 0)); do
    case "$1" in
        --title)      title="${2:?}"; shift 2 ;;
        --commit)     commit="${2:?}"; shift 2 ;;
        --files)      files="${2:?}"; shift 2 ;;
        --check)      check="${2:?}"; shift 2 ;;
        --summary)    summary="${2:?}"; shift 2 ;;
        --notes)      notes="${2:?}"; shift 2 ;;
        --progress)   PROGRESS="${2:?}"; shift 2 ;;
        --unverified) UNVERIFIED="${2:?}"; shift 2 ;;
        --done)       DONE="${2:?}"; shift 2 ;;
        *) die "unknown option: $1" ;;
    esac
done

[[ -n $title && -n $commit && -n $files ]] \
    || die "--title, --commit and --files are required"
if [[ $target == unverified ]]; then
    [[ -n $check ]] || die "unverified move requires --check"
    [[ -z $summary ]] || die "--summary is only valid for done moves"
else
    [[ -n $summary ]] || die "done move requires --summary"
    [[ -z $check ]] || die "--check is only valid for unverified moves"
    [[ -z $notes ]] || die "--notes is only valid for unverified moves"
fi

[[ -f $PROGRESS ]] || die "$PROGRESS not found"
[[ -f $UNVERIFIED && -f $DONE ]] || die "target files not found"

# Locate the [~] block: from its heading to the next "## " heading or EOF.
mapfile -t inprog < <(grep -n '^## \[~\] ' "$PROGRESS")
((${#inprog[@]} == 1)) || die "expected exactly one [~] block in progress.md, found ${#inprog[@]}"
start="${inprog[0]%%:*}"

block_title="$(sed -n "${start}s/^## \[~\] //p" "$PROGRESS")"
[[ $block_title == "$title" ]] \
    || die "title mismatch: progress.md has \"$block_title\", got --title \"$title\""

end="$(awk -v s="$start" 'NR > s && /^## / { print NR - 1; exit }' "$PROGRESS")"
[[ -n $end ]] || end="$(wc -l < "$PROGRESS")"

# Refuse duplicates in the target: the block title must not exist yet.
target_file="$UNVERIFIED"
[[ $target == "done" ]] && target_file="$DONE"
if grep -qF -- "$title" "$target_file"; then
    die "\"$title\" already exists in $target_file"
fi

# Cut the block from progress.md. The range ends before the next "## "
# heading, so the separator that followed the block goes with it and the
# separator before the block remains: exactly one "---" is left.
{
    sed -n "1,$((start - 1))p" "$PROGRESS"
    sed -n "$((end + 1)),\$p" "$PROGRESS"
} > "$PROGRESS.tmp"
mv "$PROGRESS.tmp" "$PROGRESS"

today="$(date +%F)"

if [[ $target == unverified ]]; then
    grep -q "^## $today$" "$UNVERIFIED" || printf '\n## %s\n' "$today" >> "$UNVERIFIED"
    {
        printf -- '- [ ] %s\n' "$title"
        # shellcheck disable=SC2016
        printf '      | commit: `%s`\n' "$commit"
        # shellcheck disable=SC2016
        printf '      | files: `%s`\n' "$files"
        printf '      | Check: %s\n' "$check"
        [[ -z $notes ]] || printf '      | Notes: %s\n' "$notes"
    } >> "$UNVERIFIED"
else
    grep -q "^## $today$" "$DONE" || printf '\n## %s\n' "$today" >> "$DONE"
    # shellcheck disable=SC2016
    printf -- '- [x] %s | commit: `%s` | files: `%s` | done: %s\n' \
        "$title" "$commit" "$files" "$summary" >> "$DONE"
fi

printf 'task-move: "%s" moved to %s\n' "$title" "$target_file"
