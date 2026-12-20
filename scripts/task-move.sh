#!/usr/bin/env bash
# Move a task file between the personal/ status folders (docs/agents/task-files.md).
# Status is the folder; the file name (NNN-slug.md) never changes.
#
# Usage:
#   task-move.sh <status> --title <t> [--commit <hash>] [--files <paths>]
#                [--check <text>] [--summary <text>] [--notes <text>]
#                [--root <dir>]
#
# <status> is one of: todo doing unverified blocked done.
# The file is the one whose line 1 is exactly "# <title>", searched in every
# status folder. Its meta block (see docs/agents/task-files.md) is updated in place;
# keys the command does not touch are kept. A file already sitting in
# <status> is not moved, only its meta block is updated. --notes appends to
# an existing notes value instead of replacing it.
#
# Refuses (exit 1, changes nothing) when the title matches no file or more
# than one.
#
# --root points at a directory holding personal/; it exists for the test
# suite. Metadata rules: unverified needs --check, done needs --summary,
# both need --commit and --files; --notes is valid everywhere except done.
# --files takes one quoted, space-separated list: --files "a.sh b.sh".
# Re-running with the same status updates the meta block in place; repeat
# the flags that status requires.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PERSONAL="$ROOT/personal"

STATUSES=(todo doing unverified blocked "done")
META_KEYS='date|commit|files|check|done|notes'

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
Usage: task-move.sh <status> --title <t> [--commit <hash>] [--files <paths>]
               [--check <text>] [--summary <text>] [--notes <text>] [--root <dir>]

Moves the task file whose "# <title>" heading matches --title into
<status> (todo doing unverified blocked done), updating the file's meta
block (docs/agents/task-files.md). A file already in <status> is only updated,
not moved. The file name keeps its NNN-slug. Refuses without changes on
an unknown or duplicated title.

unverified moves need --commit, --files and --check; done moves need
--commit, --files and --summary. --notes is valid everywhere except done.
EOF
    exit 2
}

if (($# == 0)); then usage; fi
case "$1" in
    -h|--help) usage ;;
    *) target="$1"; shift ;;
esac
[[ " ${STATUSES[*]} " == *" $target "* ]] \
    || die "unknown status: $target (expected one of: ${STATUSES[*]})"

while (($# > 0)); do
    case "$1" in
        --title)   title="${2:?}"; shift 2 ;;
        --commit)  commit="${2:?}"; shift 2 ;;
        --files)   files="${2:?}"; shift 2 ;;
        --check)   check="${2:?}"; shift 2 ;;
        --summary) summary="${2:?}"; shift 2 ;;
        --notes)   notes="${2:?}"; shift 2 ;;
        --root)    PERSONAL="${2:?}/personal"; shift 2 ;;
        *) die "unknown option: $1" ;;
    esac
done

[[ -n $title ]] || die "--title is required"
case "$target" in
    unverified)
        [[ -n $check ]] || die "unverified move requires --check"
        [[ -n $commit && -n $files ]] || die "--commit and --files are required"
        [[ -z $summary ]] || die "--summary is only valid for done moves"
        ;;
    done)
        [[ -n $summary ]] || die "done move requires --summary"
        [[ -n $commit && -n $files ]] || die "--commit and --files are required"
        [[ -z $check ]] || die "--check is only valid for unverified moves"
        [[ -z $notes ]] || die "--notes is only valid for moves except done"
        ;;
    *)
        [[ -z $check ]] || die "--check is only valid for unverified moves"
        [[ -z $summary ]] || die "--summary is only valid for done moves"
        ;;
esac

for status in "${STATUSES[@]}"; do
    [[ -d $PERSONAL/$status ]] || die "$PERSONAL/$status not found"
done

# --- locate the file: line 1 is exactly "# <title>", in every folder. A body
# line that looks like a heading does not match. A file already in the target
# folder is found here too and gets an in-place meta update instead of a move. --
heading="# $title"
matches=()
for status in "${STATUSES[@]}"; do
    for f in "$PERSONAL/$status"/*.md; do
        [[ -e $f ]] || continue
        if [[ $(head -n1 "$f") == "$heading" ]]; then
            matches+=("$f")
        fi
    done
done
((${#matches[@]} == 1)) \
    || die "title \"$title\" matches ${#matches[@]} files (need exactly 1): ${matches[*]}"

src="${matches[0]}"
dest="$PERSONAL/$target/$(basename "$src")"

# --- update the meta block ---------------------------------------------------
# The keys to write go into a temp file in the same meta format (a known-key
# line plus 2-space indented continuations). awk then merges them into the
# task file's meta block: keys are written in the canonical order of
# docs/agents/task-files.md (date, commit, files, check, done, notes), set
# keys take the new value, notes appends. A file without a meta block gets
# one. The meta block is the trailing "---" whose following lines are all
# blank, meta keys or indented continuations (a "---" rule inside the body
# does not count), and it runs to the end of the file; everything else is
# body and stays untouched. A value spans from its key line to the next key
# line and includes blank lines: agents hand-edit task files, so paragraph
# breaks inside a value are real and are re-emitted as-is (task 124).
meta_entry() { # $1=key $2=value (value may span lines)
    # Input lines are re-indented to the documented format: leading
    # whitespace is stripped before the fixed indent is added, so a
    # pre-indented --notes line cannot stack into a 4-space continuation
    # (docs/agents/task-files.md).
    local key="$1" value="$2" rest line
    line="${value%%$'\n'*}"
    printf '%s: %s\n' "$key" "${line#"${line%%[![:space:]]*}"}"
    [[ $value == *$'\n'* ]] || return 0
    rest="${value#*$'\n'}"
    while :; do
        line="${rest%%$'\n'*}"
        printf '  %s\n' "${line#"${line%%[![:space:]]*}"}"
        [[ $rest == *$'\n'* ]] || break
        rest="${rest#*$'\n'}"
    done
}

sets_file="$(mktemp)"
tmp_file="$dest.tmp"
trap 'rm -f "$sets_file" "$tmp_file"' EXIT

{
    meta_entry date "$(date +%F)"
    [[ -z $commit ]] || meta_entry commit "\`$commit\`"
    [[ -z $files ]] || meta_entry files "\`$files\`"
    [[ -z $check ]] || meta_entry check "$check"
    [[ -z $summary ]] || meta_entry "done" "$summary"
    [[ -z $notes ]] || meta_entry notes "$notes"
} >> "$sets_file"

meta_start=""
mapfile -t dash_lines < <(grep -n '^---$' "$src" | cut -d: -f1)
for ((i = ${#dash_lines[@]} - 1; i >= 0; i--)); do
    cand="${dash_lines[i]}"
    # The candidate opens the meta block only if every non-empty line after
    # it is a meta key or an indented continuation; otherwise it is a rule
    # inside the body and the file gets a fresh meta block appended.
    if awk -v s="$cand" -v keys="$META_KEYS" '
        FNR > s {
            if ($0 ~ /^[[:space:]]*$/) next
            if ($0 ~ "^(" keys "):" || $0 ~ /^[[:space:]]/) next
            exit 1
        }
    ' "$src"; then
        meta_start="$cand"
        break
    fi
done

awk -v sets="$sets_file" -v mstart="$meta_start" -v keys="$META_KEYS" '
    BEGIN {
        nkeys = split(keys, keyorder, "|")
    }
    # First file: the keys to write, in meta format. FILENAME comparison
    # instead of NR == FNR: the sets file is never empty (date is always
    # written), but the check must not depend on that.
    FILENAME == sets {
        if ($0 ~ "^(" keys "):") {
            curkey = substr($0, 1, index($0, ":") - 1)
            want[curkey] = $0
            next
        }
        if (curkey != "" && $0 ~ /^[[:space:]]/) {
            want[curkey] = want[curkey] "\n" $0
            next
        }
        curkey = ""
        next
    }
    # Second file: the task file. The meta block (mstart) is buffered,
    # parsed, then merged with the new keys; the body passes through.
    mstart != "" && FNR == mstart { print "---"; next }
    mstart != "" && FNR > mstart  { meta[++nm] = $0; next }
    { print }
    END {
        cur = ""
        for (i = 1; i <= nm; i++) {
            line = meta[i]
            if (line ~ "^(" keys "):") {
                key = substr(line, 1, index(line, ":") - 1)
                have[key] = line
                cur = key
            } else if (cur != "" && (line ~ /^[[:space:]]/ || line ~ /^[[:space:]]*$/)) {
                # A continuation or a blank line belongs to the value of the
                # key line above it. Blank lines only stay inside a value
                # (task 124): a blank line before the first key line belongs
                # to no value and is not re-emitted.
                have[cur] = have[cur] "\n" line
            } else {
                cur = ""
            }
        }
        if (mstart == "") { print ""; print "---" }
        for (i = 1; i <= nkeys; i++) {
            k = keyorder[i]
            if (!(k in want) && !(k in have)) continue
            if (!(k in want)) { print have[k]; continue }
            # --notes appends to an existing notes value: the original
            # "notes:" line and its continuations stay, and the lines of
            # the new value join them as indented continuations. Other
            # keys replace.
            if (k == "notes" && (k in have)) {
                print have[k]
                n = split(want[k], wl, "\n")
                sub("^notes: ", "", wl[1])
                print "  " wl[1]
                for (j = 2; j <= n; j++) print wl[j]
                continue
            }
            print want[k]
        }
    }
' "$sets_file" "$src" > "$tmp_file"

# The file moves only once the merged file exists: if the merge fails, the
# task stays in its original folder with its original metadata. A file that
# was already in the target folder is updated in place, not moved.
if [[ $src != "$dest" ]]; then
    mv -- "$src" "$PERSONAL/$target/"
fi
mv -- "$tmp_file" "$dest"

if [[ $src != "$dest" ]]; then
    printf 'task-move: "%s" moved to %s/%s\n' "$title" "$target" "$(basename "$dest")"
else
    printf 'task-move: "%s" updated in %s/%s\n' "$title" "$target" "$(basename "$dest")"
fi
