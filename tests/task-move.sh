#!/usr/bin/env bash
# task-move.sh: moving the first [~] task block between task files keeps
# every file in its documented format (docs/task-files.md).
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
    cat > "$TMP/progress.md" <<'EOF'
# Dotfiles — plan and status

---

## [~] Task Alpha
One-sentence description.

- [ ] sub one
- [ ] sub two

Notes: something worth remembering

---

## [ ] Task Beta
Another task.
EOF
    cat > "$TMP/unverified.md" <<EOF
# Dotfiles — done but not verified live

---

## $TODAY

- [ ] Older task
      | commit: \`abc1234\`
      | files: \`x.sh\`
      | Check: something
EOF
    cat > "$TMP/done.md" <<EOF
# Done

## $TODAY

- [x] Ancient | commit: \`abc1234\` | files: \`x.sh\` | done: it works
EOF
}

teardown() { rm -rf "$TMP"; }

run_move() {
    "$SCRIPT" "$@" --progress "$TMP/progress.md" \
        --unverified "$TMP/unverified.md" --done "$TMP/done.md"
}

# --- unverified: happy path -------------------------------------------------
setup
if run_move unverified --title "Task Alpha" --commit deadbee \
        --files "a.sh, b.sh" --check "run a.sh and b.sh"; then
    pass "unverified move exits 0"
else
    fail "unverified move exited non-zero"
fi

if grep -q 'Task Alpha' "$TMP/progress.md"; then
    fail "progress.md still contains the moved block"
else
    pass "progress.md no longer contains the moved block"
fi

if grep -q 'Task Beta' "$TMP/progress.md"; then
    pass "progress.md keeps the remaining block"
else
    fail "progress.md lost the remaining block"
fi

seps="$(grep -c '^---$' "$TMP/progress.md")"
if [[ $seps -eq 1 ]]; then
    pass "cut leaves exactly one --- separator"
else
    fail "cut left $seps --- separators (expected 1)"
fi

# shellcheck disable=SC2016
if grep -q "^- \[ \] Task Alpha$" "$TMP/unverified.md" \
    && grep -q '^      | commit: `deadbee`$' "$TMP/unverified.md" \
    && grep -q '^      | files: `a.sh, b.sh`$' "$TMP/unverified.md" \
    && grep -q '^      | Check: run a.sh and b.sh$' "$TMP/unverified.md"; then
    pass "unverified block has the documented format"
else
    fail "unverified block does not match docs/task-files.md format"
fi
teardown

# --- done: happy path -------------------------------------------------------
setup
if run_move "done" --title "Task Alpha" --commit deadbee \
        --files "a.sh" --summary "verified on the live machine"; then
    pass "done move exits 0"
else
    fail "done move exited non-zero"
fi

# shellcheck disable=SC2016
if grep -q '^- \[x\] Task Alpha | commit: `deadbee` | files: `a.sh` | done: verified on the live machine$' "$TMP/done.md"; then
    pass "done block is the documented one-liner"
else
    fail "done block does not match docs/task-files.md one-liner"
fi

if grep -q 'Task Alpha' "$TMP/progress.md"; then
    fail "progress.md still contains the moved block (done move)"
else
    pass "progress.md no longer contains the moved block (done move)"
fi
teardown

# --- date heading is created when missing -----------------------------------
setup
# remove today's heading from unverified.md, keep an older date
cat > "$TMP/unverified.md" <<'EOF'
# Dotfiles — done but not verified live

---

## 2020-01-01

- [ ] Ancient task
      | commit: `abc1234`
      | files: `x.sh`
      | Check: something
EOF
run_move unverified --title "Task Alpha" --commit deadbee \
    --files "a.sh" --check "check it" >/dev/null 2>&1
if grep -q "^## $TODAY$" "$TMP/unverified.md"; then
    pass "missing date heading is created"
else
    fail "missing date heading was not created"
fi
teardown

# --- refuses: no [~] block ---------------------------------------------------
setup
sed -i 's/^## \[~\] Task Alpha/## [ ] Task Alpha/' "$TMP/progress.md"
cp "$TMP/progress.md" "$TMP/progress.orig"
if run_move unverified --title "Task Alpha" --commit deadbee \
        --files "a.sh" --check "check it" >/dev/null 2>&1; then
    fail "move with no [~] block exited 0"
else
    pass "move with no [~] block is refused"
fi
if cmp -s "$TMP/progress.md" "$TMP/progress.orig" \
    && ! grep -q 'Task Alpha' "$TMP/unverified.md"; then
    pass "refusal changes nothing"
else
    fail "refusal modified files"
fi
teardown

# --- refuses: ambiguous, two [~] blocks --------------------------------------
setup
printf '\n## [~] Task Gamma\nAnother in-progress task.\n' >> "$TMP/progress.md"
cp "$TMP/progress.md" "$TMP/progress.orig"
if run_move unverified --title "Task Alpha" --commit deadbee \
        --files "a.sh" --check "check it" >/dev/null 2>&1; then
    fail "move with two [~] blocks exited 0"
else
    pass "move with two [~] blocks is refused"
fi
if cmp -s "$TMP/progress.md" "$TMP/progress.orig"; then
    pass "ambiguous refusal changes nothing"
else
    fail "ambiguous refusal modified progress.md"
fi
teardown

# --- refuses: title already in the target ------------------------------------
setup
# shellcheck disable=SC2016
printf '\n- [ ] Task Alpha\n      | commit: \`old1111\`\n' >> "$TMP/unverified.md"
cp "$TMP/progress.md" "$TMP/progress.orig"
cp "$TMP/unverified.md" "$TMP/unverified.orig"
if run_move unverified --title "Task Alpha" --commit deadbee \
        --files "a.sh" --check "check it" >/dev/null 2>&1; then
    fail "move with duplicate title exited 0"
else
    pass "move with duplicate title is refused"
fi
if cmp -s "$TMP/progress.md" "$TMP/progress.orig" \
    && cmp -s "$TMP/unverified.md" "$TMP/unverified.orig"; then
    pass "duplicate refusal changes nothing"
else
    fail "duplicate refusal modified files"
fi
teardown

# --- refuses: title mismatch with the block heading --------------------------
setup
if run_move unverified --title "Wrong Title" --commit deadbee \
        --files "a.sh" --check "check it" >/dev/null 2>&1; then
    fail "move with mismatched title exited 0"
else
    pass "move with mismatched title is refused"
fi
if grep -q 'Task Alpha' "$TMP/progress.md" \
    && ! grep -q 'Wrong Title' "$TMP/unverified.md"; then
    pass "mismatch refusal changes nothing"
else
    fail "mismatch refusal modified files"
fi
teardown

# --- last block at EOF: trailing separator goes with the block ---------------
setup
cat > "$TMP/progress.md" <<'EOF'
# Dotfiles — plan and status

---

## [~] Task Alpha
Only task.

---
EOF
run_move unverified --title "Task Alpha" --commit deadbee \
    --files "a.sh" --check "check it" >/dev/null 2>&1
seps="$(grep -c '^---$' "$TMP/progress.md")"
if [[ $seps -eq 1 ]]; then
    pass "cutting the last block leaves exactly one --- separator"
else
    fail "cutting the last block left $seps --- separators (expected 1)"
fi
teardown

# --- refuses: missing required metadata --------------------------------------
setup
if run_move unverified --title "Task Alpha" --commit deadbee >/dev/null 2>&1; then
    fail "move without --files/--check exited 0"
else
    pass "move without --files/--check is refused"
fi
teardown

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
