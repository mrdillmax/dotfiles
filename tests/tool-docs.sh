#!/usr/bin/env bash
# Stamp guard for docs/agents/tool-docs/ (the "optional mechanical check"
# task 085 asked for): every per-tool *.md carries at least one verification
# stamp, its header states the verification date and a version, and it is
# listed in INDEX.md. The directory is tracked, so a clone that has it is
# guarded; the absent path below keeps a checkout without it green. fixture
# directories prove the
# checker itself is not vacuous (a stamp rule that matches everything would
# otherwise stay green on drift too).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# perl does the stamp matching: stamps may span lines, so slurp each file
# (-0777) instead of grepping line by line.
if ! command -v perl >/dev/null 2>&1; then
    pass "tool-docs stamp checks skipped (perl is not installed)"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

# check_dir <dir>: print one violation line per problem file, rc 0 when clean.
# A stamp is a bracketed group — possibly multiline — holding a spaced pipe
# " | " or a verification date (20YY-MM-DD). The real files deviate from the
# "[version | date | source]" order INDEX.md describes (source first, 2-field
# and pipe-less variants), so the rule accepts any of them. The literal
# "Stamp format: `[version | date | source]`" note every file header carries
# is stripped first: it would otherwise count as a stamp and mask an
# unstamped file. INDEX.md and INVENTORY.md are the meta files, not per-tool
# docs: INVENTORY.md verifies rows via its "Verified <date>" header instead
# of per-fact stamps, so both are exempt. The header rule covers INDEX.md's
# "File header states the tool, version, and verification date": the first
# 12 lines carry a 20YY-MM-DD date and a package version (pacman form, or
# "not installed" for tools the host lacks).
check_dir() {
    local dir="$1" f name header rc=0
    [[ -f "$dir/INDEX.md" ]] || { printf 'INDEX.md missing\n'; return 1; }
    for f in "$dir"/*.md; do
        name="$(basename "$f")"
        [[ "$name" == "INDEX.md" || "$name" == "INVENTORY.md" ]] && continue
        perl -0777 -ne '
            s/\[version \| date \| source\]//g;
            exit 0 if /\[[^\]\[]*\s\|\s[^\]\[]*\]/
                   || /\[[^\]\[]*20\d{2}-\d{2}-\d{2}[^\]\[]*\]/;
            exit 1;
        ' "$f" || { printf '%s: no verification stamp\n' "$name"; rc=1; }
        header="$(head -12 "$f")"
        grep -qE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' <<<"$header" \
            || { printf '%s: header has no verification date\n' "$name"; rc=1; }
        grep -qE '([0-9]+:[0-9]|[0-9]+\.[0-9]+)|not installed' <<<"$header" \
            || { printf '%s: header has no version\n' "$name"; rc=1; }
        grep -qF "\`$name\`" "$dir/INDEX.md" \
            || { printf '%s: not listed in INDEX.md\n' "$name"; rc=1; }
    done
    ((rc == 0))
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --- fixtures: the checker must catch both violation kinds -------------------
# t.md: stamped (incl. a multiline stamp) and listed — must not be flagged.
# t2.md: stamped but unlisted — the listing check must fire.
# t3.md: only the format note, no real stamp, listed — the stamp check must
# fire (without the note-stripping, the note's " | " would pass it).
# t4.md: stamped and listed, but date/version sit past line 12 — the header
# check must fire while the stamp and listing checks stay quiet.
fix="$work/tool-docs"
mkdir -p "$fix"
cat >"$fix/t.md" <<'EOF'
# Tool t

Stamp format: `[version | date | source]`, see `INDEX.md`.

- fact `[man t(1) | 1.0-1 | 2026-12-18]`
- multiline `[repo helper.sh:1-10 |
  1.0-1 | 2026-12-18]`
EOF
cat >"$fix/t2.md" <<'EOF'
# Tool t2

Stamp format: `[version | date | source]`, see `INDEX.md`.

- fact `[man t2(1) | 2.0-1 | 2026-12-18]`
EOF
cat >"$fix/t3.md" <<'EOF'
# Tool t3

Stamp format: `[version | date | source]`, see `INDEX.md`.

- fact `[man t3(1)]`
EOF
cat >"$fix/t4.md" <<'EOF'
# Tool t4

- fact `[man t4(1) | source only]`

(a)
(b)
(c)
(d)
(e)
(f)
(g)
(h)
(i)
(j)
(k)

Verified 2026-12-18 against 4.0-1.
EOF
cat >"$fix/INDEX.md" <<'EOF'
# Index

| Want | File |
|---|---|
| t | `t.md` |
| t3 | `t3.md` |
| t4 | `t4.md` |
EOF

out="$(check_dir "$fix")"
rc=$?
if ((rc != 0)) \
    && [[ $out == *"t2.md: not listed in INDEX.md"* ]] \
    && [[ $out == *"t3.md: no verification stamp"* ]] \
    && [[ $out == *"t4.md: header has no verification date"* ]] \
    && [[ $out != *"t.md"* ]]; then
    pass "flags an unlisted file, a stamp-less file, a header-less file, passes a clean one"
else
    fail "fixtures (rc=$rc, out: $out)"
fi

# --- fixtures: a fully stamped and listed directory stays green --------------
clean="$work/clean"
mkdir -p "$clean"
cat >"$clean/ok.md" <<'EOF'
# Tool ok

- fact `[man ok(1) | 1.0-1 | 2026-12-18]`
EOF
cat >"$clean/INDEX.md" <<'EOF'
# Index

| Want | File |
|---|---|
| ok | `ok.md` |
EOF
if check_dir "$clean"; then
    pass "passes a fully stamped and listed directory"
else
    fail "clean fixture (out: $(check_dir "$clean"))"
fi

# --- the real directory: skip green when absent, guard when present ----------
real="$ROOT/docs/agents/tool-docs"
if [[ ! -d "$real" ]]; then
    pass "docs/agents/tool-docs absent: guard skipped"
elif out="$(check_dir "$real")"; then
    pass "docs/agents/tool-docs: every per-tool file stamped and listed"
else
    fail "docs/agents/tool-docs violations: $out"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
