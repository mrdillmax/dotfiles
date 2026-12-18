#!/usr/bin/env bash
# task-move.sh: moving task files between the personal/ status folders keeps
# the file name, the body and the meta block intact (docs/agents/task-files.md).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/scripts/task-move.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

TODAY="$(date +%F)"

setup() {
    TMP="$(mktemp -d)"
    PERSONAL="$TMP/personal"
    mkdir -p "$PERSONAL"/{todo,doing,unverified,blocked,done}
    cat > "$PERSONAL/todo/001-alpha.md" <<'EOF'
# Task Alpha
One-sentence description.

- [ ] sub one
- [ ] sub two
EOF
    cat > "$PERSONAL/doing/002-beta.md" <<'EOF'
# Task Beta
Body with a standalone rule:
---
More body after the rule.
EOF
    cat > "$PERSONAL/unverified/003-gamma.md" <<'EOF'
# Task Gamma

---
date: 2020-01-01
commit: `old111`
files: `x.sh`
check:
  1. first check item
  2. second check item
notes: keep me
EOF
}

teardown() { rm -rf "$TMP"; }

move() { "$SCRIPT" "$@" --root "$TMP"; }

# --- todo -> unverified: meta block is created -------------------------------
setup
if move unverified --title "Task Alpha" --commit deadbee \
        --files "a.sh, b.sh" --check "run both"; then
    pass "unverified move exits 0"
else
    fail "unverified move exited non-zero"
fi

if [[ -f "$PERSONAL/unverified/001-alpha.md" ]] \
    && [[ ! -e "$PERSONAL/todo/001-alpha.md" ]]; then
    pass "file moved from todo/ to unverified/ with its name"
else
    fail "file not moved (name or folder wrong)"
fi

if grep -q '^- \[ \] sub one$' "$PERSONAL/unverified/001-alpha.md"; then
    pass "body is preserved"
else
    fail "body was lost"
fi

# shellcheck disable=SC2016
if grep -q "^date: $TODAY$" "$PERSONAL/unverified/001-alpha.md" \
    && grep -q '^commit: `deadbee`$' "$PERSONAL/unverified/001-alpha.md" \
    && grep -q '^files: `a.sh, b.sh`$' "$PERSONAL/unverified/001-alpha.md" \
    && grep -q '^check: run both$' "$PERSONAL/unverified/001-alpha.md"; then
    pass "created meta block has the documented keys"
else
    fail "created meta block does not match docs/agents/task-files.md"
fi
teardown

# --- unverified -> done: meta is updated in place, check and notes kept ------
setup
if move "done" --title "Task Gamma" --commit beef000 \
        --files "x.sh" --summary "verified on the live machine"; then
    pass "done move exits 0"
else
    fail "done move exited non-zero"
fi

gamma="$PERSONAL/done/003-gamma.md"
if [[ -f $gamma ]] && [[ ! -e "$PERSONAL/unverified/003-gamma.md" ]]; then
    pass "file moved from unverified/ to done/"
else
    fail "file not moved (done)"
fi

# shellcheck disable=SC2016
if grep -q "^date: $TODAY$" "$gamma" \
    && grep -q '^commit: `beef000`$' "$gamma" \
    && grep -q '^done: verified on the live machine$' "$gamma"; then
    pass "meta keys are updated and done is appended"
else
    fail "meta keys were not updated"
fi

if grep -q '^check:$' "$gamma" \
    && grep -q '^  1. first check item$' "$gamma" \
    && grep -q '^  2. second check item$' "$gamma" \
    && grep -q '^notes: keep me$' "$gamma"; then
    pass "untouched keys (multi-line check, notes) are kept"
else
    fail "untouched keys were lost"
fi

# Key order: the canonical date, commit, files, check, done, notes
# (docs/agents/task-files.md); done joins in its canonical place.
order="$(grep '^[A-Za-z]*:' "$gamma" | sed 's/:.*//' | tr '\n' ' ')"
if [[ $order == "date commit files check done notes " ]]; then
    pass "meta keys follow the canonical order"
else
    fail "meta key order changed: $order"
fi
teardown

# --- a "---" rule in the body is not mistaken for the meta block -------------
setup
if move unverified --title "Task Beta" --commit cafe111 \
        --files "b.sh" --check "check beta"; then
    pass "move of a file with a body rule exits 0"
else
    fail "move of a file with a body rule exited non-zero"
fi

beta="$PERSONAL/unverified/002-beta.md"
# shellcheck disable=SC2016
if grep -q '^More body after the rule.$' "$beta" \
    && grep -q '^commit: `cafe111`$' "$beta"; then
    pass "body rule kept and a fresh meta block appended"
else
    fail "body rule handling broke the file"
fi
teardown

# --- refuses: unknown title ---------------------------------------------------
setup
if move blocked --title "No Such Task" >/dev/null 2>&1; then
    fail "move with an unknown title exited 0"
else
    pass "move with an unknown title is refused"
fi
if [[ -f "$PERSONAL/todo/001-alpha.md" ]] && [[ -z $(ls "$PERSONAL/blocked") ]]; then
    pass "unknown-title refusal changes nothing"
else
    fail "unknown-title refusal modified files"
fi
teardown

# --- refuses: ambiguous title --------------------------------------------------
setup
cp "$PERSONAL/todo/001-alpha.md" "$PERSONAL/todo/099-alpha-dupe.md"
if move blocked --title "Task Alpha" >/dev/null 2>&1; then
    fail "move with two matching files exited 0"
else
    pass "move with two matching files is refused"
fi
if [[ -f "$PERSONAL/todo/001-alpha.md" ]] && [[ -f "$PERSONAL/todo/099-alpha-dupe.md" ]]; then
    pass "ambiguous refusal changes nothing"
else
    fail "ambiguous refusal modified files"
fi
teardown

# --- refuses: title already in the target --------------------------------------
setup
printf '# Task Gamma\n\n---\ndate: 2020-01-01\n' \
    > "$PERSONAL/unverified/098-gamma-dupe.md"
if move unverified --title "Task Gamma" --commit x --files y \
        --check z >/dev/null 2>&1; then
    fail "move onto an existing title exited 0"
else
    pass "move onto an existing title is refused"
fi
if [[ -f "$PERSONAL/unverified/003-gamma.md" ]] \
    && [[ -f "$PERSONAL/unverified/098-gamma-dupe.md" ]]; then
    pass "duplicate refusal changes nothing"
else
    fail "duplicate refusal modified files"
fi
teardown

# --- a task already in the target folder is updated in place -------------------
setup
if move doing --title "Task Beta" --notes "waiting on the user" \
        >/dev/null 2>&1; then
    pass "in-place meta update exits 0"
else
    fail "in-place meta update exited non-zero"
fi
beta="$PERSONAL/doing/002-beta.md"
if [[ -f $beta ]] \
    && [[ $(find "$PERSONAL" -name '002-beta.md' | wc -l) -eq 1 ]]; then
    pass "in-place update does not move or duplicate the file"
else
    fail "in-place update moved or duplicated the file"
fi
if grep -q '^More body after the rule.$' "$beta" \
    && grep -q "^date: $TODAY$" "$beta" \
    && grep -q '^notes: waiting on the user$' "$beta"; then
    pass "in-place update writes the meta block and keeps the body"
else
    fail "in-place update broke the file"
fi
teardown

# --- --notes appends to an existing notes value --------------------------------
setup
cat > "$PERSONAL/doing/005-delta.md" <<'EOF'
# Task Delta
Body line.

---
date: 2020-01-01
commit: `old222`
notes: first note
  old continuation
EOF
if move doing --title "Task Delta" --notes "second note" >/dev/null 2>&1; then
    pass "notes append on an existing meta block exits 0"
else
    fail "notes append exited non-zero"
fi
delta="$PERSONAL/doing/005-delta.md"
if [[ -f $delta ]] \
    && [[ $(find "$PERSONAL" -name '005-delta.md' | wc -l) -eq 1 ]]; then
    pass "notes append keeps the file in its folder"
else
    fail "notes append moved or duplicated the file"
fi
# shellcheck disable=SC2016
if grep -q '^notes: first note$' "$delta" \
    && grep -q '^  old continuation$' "$delta" \
    && grep -q '^  second note$' "$delta" \
    && grep -q '^commit: `old222`$' "$delta" \
    && grep -q "^date: $TODAY$" "$delta"; then
    pass "the old notes text is kept and the new one appended"
else
    fail "notes were overwritten instead of appended"
fi
cont_line="$(grep -n '^  old continuation$' "$delta" | cut -d: -f1)"
new_line="$(grep -n '^  second note$' "$delta" | cut -d: -f1)"
if [[ $new_line -eq $((cont_line + 1)) ]]; then
    pass "the appended note continues the notes value in order"
else
    fail "the appended note is not a continuation of notes"
fi
teardown

# --- pre-indented --notes input is normalized to the 2-space format -------------
# meta_entry adds the documented 2-space continuation indent itself; lines
# that already carry indentation must not stack into a 4-space continuation
# (docs/agents/task-files.md).
setup
cat > "$PERSONAL/todo/006-indent.md" <<'EOF'
# Task Indent
Body line.
EOF
if move unverified --title "Task Indent" --commit deadbee \
        --files "i.sh" --check "c" \
        --notes $' first leading space\n  two-space line\n\ttab line' \
        >/dev/null 2>&1; then
    pass "notes append with pre-indented input exits 0"
else
    fail "notes append with pre-indented input exited non-zero"
fi
indent="$PERSONAL/unverified/006-indent.md"
if grep -qxF 'notes: first leading space' "$indent" \
    && grep -qxF '  two-space line' "$indent" \
    && grep -qxF '  tab line' "$indent"; then
    pass "pre-indented note lines are re-indented to two spaces"
else
    fail "pre-indented note lines kept their input indentation"
fi
if grep -q '^   ' "$indent"; then
    fail "a three-or-more-space continuation reached the file"
else
    pass "no over-indented continuation in the meta block"
fi
teardown

# --- blank lines inside a meta value are kept as-is -----------------------------
# Regression for the silent loss (task 124): a blank line inside a meta value
# used to end the continuation parse and every line after it was dropped
# without error. Agents hand-edit task files, so paragraph breaks inside
# values are real; the merge must re-emit them as-is.
setup
printf '# Task Blank\nBody line.\n\n---\ndate: 2020-01-01\nnotes: first\n  para\n\n  second paragraph\n' \
    > "$PERSONAL/todo/005-blank.md"
if move unverified --title "Task Blank" --commit deadbee \
        --files "b.sh" --check "c" --notes "n"; then
    pass "move with a blank line inside notes exits 0"
else
    fail "move with a blank line inside notes exited non-zero"
fi
blank="$PERSONAL/unverified/005-blank.md"
if grep -qxF 'Body line.' "$blank" \
    && grep -qxF '  para' "$blank" \
    && grep -qxF '  second paragraph' "$blank"; then
    pass "every line of a value with a blank line survives"
else
    fail "lines after a blank line inside a value were dropped"
fi
para_line="$(grep -n -x '  para' "$blank" | cut -d: -f1)"
next1="$(sed -n "$((para_line + 1))p" "$blank")"
next2="$(sed -n "$((para_line + 2))p" "$blank")"
next3="$(sed -n "$((para_line + 3))p" "$blank")"
if [[ -z $next1 ]] && [[ $next2 == "  second paragraph" ]] \
    && [[ $next3 == "  n" ]]; then
    pass "the blank line stays inside the value and the note appends after it"
else
    fail "order around the blank line broke: [${next1}|${next2}|${next3}]"
fi
teardown

# --- regression from a copy of 115: a long value with paragraph breaks ---------
# Mirrors the structure of the real task file that triggered the fix: a notes
# value with two blank-line paragraph breaks and a long indented block after
# them. The structure is mirrored, the personal text is not copied (personal/
# is git-ignored and the suite must run on a fresh clone).
setup
cat > "$PERSONAL/todo/005-mirror.md" <<'EOF'
# Task Mirror
Body line of the mirror fixture.

- [ ] sub one

---
date: 2020-01-01
notes: Split out of another task. The first paragraph spans
  two indented lines and ends here.

  FINDINGS (2026-12-11, mechanism research, pre-implementation):

  - DEAD END, verified against the source of both versions:
    the theme variable is NOT a list. The value is appended to
    the plugin names as ONE element and passed verbatim, so a
    comma-separated list would find nothing and fall through
    to the default palette. It would also break the currently
    working path of the other version, so do not try it.
    The nested continuation line at four spaces stays part of
    this bullet.
  - Per-process overrides that DO exist: the environment
    variable and the command-line argument. Both are
    per-process only; no global per-version routing mechanism
    was found, and that is the open design question here.
  - Sandbox gotcha: the stub home has no plugin configs, so
    live-config checks are not evidence of a gap. Verify
    mechanism claims against the source or the live session,
    not against sandbox runs.
EOF
cp "$PERSONAL/todo/005-mirror.md" "$TMP/mirror.orig"
if move unverified --title "Task Mirror" --commit beef000 \
        --files "m.sh" --check "run the mirror" --notes "appended note"; then
    pass "move of a value with paragraph breaks exits 0"
else
    fail "move of a value with paragraph breaks exited non-zero"
fi
mirror="$PERSONAL/unverified/005-mirror.md"
missing=0
while IFS= read -r line; do
    [[ -z $line || $line == "date: 2020-01-01" ]] && continue
    grep -qxF -- "$line" "$mirror" || missing=$((missing + 1))
done < "$TMP/mirror.orig"
if (( missing == 0 )); then
    pass "no line of the original value is dropped"
else
    fail "$missing lines of the original value were dropped"
fi
metablank="$(sed -n '/^---$/,$p' "$mirror" | grep -c '^$')"
if [[ $metablank == 2 ]]; then
    pass "the paragraph breaks inside the value are kept"
else
    fail "paragraph breaks inside the value changed: $metablank blank lines in the meta block"
fi
last_line="$(grep -n -x '    not against sandbox runs.' "$mirror" | cut -d: -f1)"
new_line="$(grep -n -x '  appended note' "$mirror" | cut -d: -f1)"
if [[ -n $last_line ]] && [[ -n $new_line ]] && (( new_line > last_line )); then
    pass "the appended note continues the value after its last line"
else
    fail "the appended note is not after the last value line"
fi
if grep -qxF -- '- [ ] sub one' "$mirror"; then
    pass "the body of the mirrored task is kept"
else
    fail "the body was lost"
fi
teardown

# --- blank lines survive in keys other than notes -------------------------------
setup
printf '# Task Epsilon\n\n---\ndate: 2020-01-01\ncheck:\n  1. first item\n\n  2. second item\n' \
    > "$PERSONAL/unverified/005-epsilon.md"
if move blocked --title "Task Epsilon"; then
    pass "move that keeps a multi-line check exits 0"
else
    fail "move that keeps a multi-line check exited non-zero"
fi
epsilon="$PERSONAL/blocked/005-epsilon.md"
if grep -qxF '  1. first item' "$epsilon" \
    && grep -qxF '  2. second item' "$epsilon"; then
    pass "a blank line inside a kept value does not drop its continuations"
else
    fail "continuations after a blank line inside a kept value were dropped"
fi
teardown

# --- refuses: the same title in the target and another folder -------------------
setup
cp "$PERSONAL/unverified/003-gamma.md" "$PERSONAL/todo/097-gamma-copy.md"
if move unverified --title "Task Gamma" --commit x --files y --check z \
        --notes n >/dev/null 2>&1; then
    fail "an ambiguous in-place update exited 0"
else
    pass "an ambiguous in-place update is refused"
fi
if [[ -f "$PERSONAL/unverified/003-gamma.md" ]] \
    && [[ -f "$PERSONAL/todo/097-gamma-copy.md" ]]; then
    pass "ambiguous in-place update changes nothing"
else
    fail "ambiguous in-place update modified files"
fi
teardown

# --- a heading-like line in the body is not a title match --------------------
setup
printf '# Other Task\n\n# Task Alpha\nbody mention\n' \
    > "$PERSONAL/todo/004-body-heading.md"
if move unverified --title "Task Alpha" --commit deadbee \
        --files a.sh --check c >/dev/null 2>&1; then
    pass "only the line-1 heading matches the title"
else
    fail "a body line made the title ambiguous"
fi
if [[ -f "$PERSONAL/todo/004-body-heading.md" ]] \
    && [[ ! -e "$PERSONAL/todo/001-alpha.md" ]]; then
    pass "the body-heading file stays in todo/"
else
    fail "the body-heading file was moved"
fi
teardown

setup
printf '# Real Title\n\n# Shadow Title\nbody mention\n' \
    > "$PERSONAL/todo/004-shadow.md"
if move blocked --title "Shadow Title" >/dev/null 2>&1; then
    fail "a body-only title was accepted"
else
    pass "a title that only appears in a body is refused"
fi
teardown

# --- refuses: missing or misplaced metadata ------------------------------------
setup
if move unverified --title "Task Alpha" --commit deadbee --files a.sh \
        >/dev/null 2>&1; then
    fail "unverified move without --check exited 0"
else
    pass "unverified move without --check is refused"
fi
if move "done" --title "Task Gamma" --commit x --files y >/dev/null 2>&1; then
    fail "done move without --summary exited 0"
else
    pass "done move without --summary is refused"
fi
if move "done" --title "Task Gamma" --commit x --files y --summary s \
        --check c >/dev/null 2>&1; then
    fail "done move with --check exited 0"
else
    pass "done move with --check is refused"
fi
if move unverified --title "Task Alpha" --commit x --files y --check c \
        --summary s >/dev/null 2>&1; then
    fail "unverified move with --summary exited 0"
else
    pass "unverified move with --summary is refused"
fi
if move someday --title "Task Alpha" >/dev/null 2>&1; then
    fail "unknown status exited 0"
else
    pass "unknown status is refused"
fi
teardown

# --- no temp files left behind --------------------------------------------------
setup
move unverified --title "Task Alpha" --commit deadbee --files a.sh \
    --check c >/dev/null 2>&1
leftovers="$(find "$PERSONAL" -name '*.tmp')"
if [[ -z $leftovers ]]; then
    pass "no .tmp files left after a move"
else
    fail "temp files left behind: $leftovers"
fi
teardown

# --- --help ---------------------------------------------------------------------
if "$SCRIPT" --help >/dev/null 2>&1; then
    fail "--help exited 0"
else
    pass "--help exits non-zero (usage)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
