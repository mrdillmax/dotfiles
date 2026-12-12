#!/usr/bin/env bash
# check-task-files.sh: layout validation of the personal/ task tree
# (docs/agents/task-files.md) — folders, names, titles, unique ids, meta
# blocks that stay the last block of their file, and meta key order.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/scripts/check-task-files.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

setup() {
    TMP="$(mktemp -d)"
    PERSONAL="$TMP/personal"
    mkdir -p "$PERSONAL"/{todo,doing,unverified,blocked,done}
}

teardown() { rm -rf "$TMP"; }

check() { # runs the checker against $TMP; sets RC and OUT
    OUT="$("$SCRIPT" --root "$TMP" 2>&1)"
    RC=$?
}

# --- empty layout is valid ------------------------------------------------------
setup
check
if ((RC == 0)) && [[ $OUT == *ok* ]]; then
    pass "empty layout exits 0"
else
    fail "empty layout rejected (rc=$RC, out=$OUT)"
fi
teardown

# --- missing personal/ is not an error ------------------------------------------
setup
rm -rf "$PERSONAL"
check
if ((RC == 0)) && [[ $OUT == *"not found"* ]]; then
    pass "missing personal/ exits 0"
else
    fail "missing personal/ rejected (rc=$RC, out=$OUT)"
fi
teardown

# --- missing status folder -------------------------------------------------------
setup
rmdir "$PERSONAL/todo"
check
if ((RC == 1)) && [[ $OUT == *"missing folder: todo"* ]]; then
    pass "missing folder fails"
else
    fail "missing folder not caught (rc=$RC, out=$OUT)"
fi
teardown

# --- bad file name ----------------------------------------------------------------
setup
touch "$PERSONAL/todo/001-Bad_Name.md"
check
if ((RC == 1)) && [[ $OUT == *"bad name"* ]]; then
    pass "bad name fails"
else
    fail "bad name not caught (rc=$RC, out=$OUT)"
fi
teardown

# --- missing "# <title>" first line ------------------------------------------------
setup
printf 'no heading here\n' > "$PERSONAL/todo/001-alpha.md"
check
if ((RC == 1)) && [[ $OUT == *'missing "# <title>"'* ]]; then
    pass "missing title fails"
else
    fail "missing title not caught (rc=$RC, out=$OUT)"
fi
teardown

# --- duplicate ids ------------------------------------------------------------------
setup
touch "$PERSONAL/todo/001-alpha.md" "$PERSONAL/doing/001-beta.md"
check
if ((RC == 1)) && [[ $OUT == *"duplicate ids"* ]]; then
    pass "duplicate ids fail"
else
    fail "duplicate ids not caught (rc=$RC, out=$OUT)"
fi
teardown

# --- valid meta block with an indented list ---------------------------------------
setup
cat > "$PERSONAL/unverified/001-alpha.md" <<'EOF'
# Task Alpha
One-sentence description.

---
date: 2020-01-01
commit: `abc1234`
files: `x.sh`
check:
  1. first check item
  2. second check item
notes: keep me
EOF
check
if ((RC == 0)); then
    pass "valid meta block accepted"
else
    fail "valid meta block rejected (rc=$RC, out=$OUT)"
fi
teardown

# --- blank lines inside a meta value are valid ----------------------------------
# task-move.sh keeps blank lines inside a value as-is (task 124); the
# validator must accept the same shape, so the two readers agree.
setup
cat > "$PERSONAL/unverified/006-zeta.md" <<'EOF'
# Task Zeta
Body.

---
date: 2020-01-01
notes: first paragraph

  second paragraph after the blank line
EOF
check
if ((RC == 0)); then
    pass "blank line inside a meta value accepted"
else
    fail "blank line inside a meta value rejected (rc=$RC, out=$OUT)"
fi
teardown

# --- meta keys out of the canonical order ------------------------------------------
setup
cat > "$PERSONAL/doing/005-epsilon.md" <<'EOF'
# Task Epsilon
Body.

---
notes: decided first
date: 2026-01-01
EOF
check
if ((RC == 1)) && [[ $OUT == *"meta keys out of order"* ]]; then
    pass "meta keys out of order fail"
else
    fail "meta keys out of order not caught (rc=$RC, out=$OUT)"
fi
teardown

# --- text appended after a meta block (the run-tasks.sh failure mode) --------------
setup
cat > "$PERSONAL/doing/002-beta.md" <<'EOF'
# Task Beta
Body.

---
date: 2026-01-01

Failed: rc=1, see personal/logs/002-beta.log
EOF
check
if ((RC == 1)) && [[ $OUT == *"meta block has text after it"* ]]; then
    pass "text after meta block fails"
else
    fail "text after meta block not caught (rc=$RC, out=$OUT)"
fi
teardown

# --- two meta blocks ----------------------------------------------------------------
setup
cat > "$PERSONAL/blocked/003-gamma.md" <<'EOF'
# Task Gamma
Body.

---
date: 2026-01-01
commit: `abc1234`

Failed: rc=124

---
date: 2026-01-02
notes: moved by the failure path
EOF
check
if ((RC == 1)) && [[ $OUT == *"meta block has text after it"* ]]; then
    pass "two meta blocks fail"
else
    fail "two meta blocks not caught (rc=$RC, out=$OUT)"
fi
teardown

# --- a "---" body rule is not a meta block, even with a near-miss key line ------
setup
cat > "$PERSONAL/doing/004-delta.md" <<'EOF'
# Task Delta
Body with a standalone rule:

---
date notes: prose, not the "date:" meta key
---
More body after the rule.
EOF
check
if ((RC == 0)); then
    pass "body rule with near-miss key line accepted"
else
    fail "body rule rejected (rc=$RC, out=$OUT)"
fi
teardown

# --- unknown option -------------------------------------------------------------------
setup
if "$SCRIPT" --bogus --root "$TMP" >/dev/null 2>&1; then
    fail "unknown option exited 0"
else
    pass "unknown option exits non-zero"
fi
teardown

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
