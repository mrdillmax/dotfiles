#!/usr/bin/env bash
# task-move.sh: moving task files between the personal/ status folders keeps
# the file name, the body and the meta block intact (docs/task-files.md).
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
    fail "created meta block does not match docs/task-files.md"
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

# Key order: date, commit, files, check, notes, done (new keys appended).
order="$(grep '^[A-Za-z]*:' "$gamma" | sed 's/:.*//' | tr '\n' ' ')"
if [[ $order == "date commit files check notes done " ]]; then
    pass "meta keys keep their order"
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
