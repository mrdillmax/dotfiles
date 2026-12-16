#!/usr/bin/env bash
# Output and exit-code contract of the diagnostic scripts (audit, doctor,
# dns-check): section headers, level lines with their exact padding, note
# lines, summary lines and the "nonzero exit only when a FAIL was reported"
# rule. Task 125 refactors their shared helper layer; this test pins the
# user-visible behaviour so the refactor must stay byte-neutral.
#
# dig, systemctl, gsettings, fc-match, unbound-checkconf, pacman and getent
# are stubbed. The stubs do not log invocations (the usual pattern): this is
# an output-contract test, so they answer from the environment (DIG_FAIL) or
# with fixed answers, and the assertions read the scripts' output. Reads of
# /etc, /sys and the repo are live: those sections only add level lines, so
# the assertions are format invariants (summary counts == level line counts,
# exit == FAIL>0), the stub-forced paths, and the one live-section line the
# XDG_STATE_HOME redirect pins ("config version: not installed yet") — never
# a fixed count of a live section.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

expect() { # expect <status> <description>
    if (( $1 == 0 )); then
        pass "$2"
    else
        fail "$2"
    fi
}

expect_in() { # expect_in <haystack> <needle> <description>
    if [[ $1 == *"$2"* ]]; then
        pass "$3"
    else
        fail "$3"
    fi
}

expect_not_in() { # expect_not_in <haystack> <needle> <description>
    if [[ $1 == *"$2"* ]]; then
        fail "$3"
    else
        pass "$3"
    fi
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/state/dotfiles"

# --- stubs ----------------------------------------------------------------------
# The stubs answer at run time (FAKE_HOME, DIG_FAIL), so no repo path or
# live state is baked into them.

cat >"$work/bin/getent" <<'EOF'
#!/bin/sh
printf 'user:x:1000:1000::%s:/bin/bash\n' "$FAKE_HOME"
EOF
# No packages and no kernels: the kernel checks degrade to warn/note.
cat >"$work/bin/pacman" <<'EOF'
#!/bin/sh
exit 1
EOF
# dig answers with an address unless DIG_FAIL is set (the forced FAIL path).
cat >"$work/bin/dig" <<'EOF'
#!/bin/sh
if [ -n "${DIG_FAIL:-}" ]; then
    exit 1
fi
printf '93.184.216.34\n'
EOF
cat >"$work/bin/systemctl" <<'EOF'
#!/bin/sh
printf 'active\n'
EOF
cat >"$work/bin/gsettings" <<'EOF'
#!/bin/sh
case "${3:-}" in
    color-scheme) printf "'prefer-dark'\n" ;;
    gtk-theme) printf "'adw-gtk3'\n" ;;
esac
EOF
# fc-match answers with the first non-flag argument (the requested family).
cat >"$work/bin/fc-match" <<'EOF'
#!/bin/sh
for a in "$@"; do
    case $a in
        -*) ;;
        *) printf '%s' "$a"; exit 0 ;;
    esac
done
EOF
cat >"$work/bin/unbound-checkconf" <<'EOF'
#!/bin/sh
printf 'No problems found.\n'
EOF
chmod +x "$work/bin"/*

printf 'nameserver 127.0.0.1\n' >"$work/resolv.conf"

run_env=(
    "HOME=$work/home"
    "FAKE_HOME=$work/home"
    "XDG_STATE_HOME=$work/state"
    "PATH=$work/bin:$PATH"
)

# --- doctor: text mode with a forced DNS failure --------------------------------

rc=0
env "${run_env[@]}" DIG_FAIL=1 bash "$ROOT/scripts/doctor.sh" \
    >"$work/doc.txt" 2>"$work/doc.err" || rc=$?
doc="$(cat "$work/doc.txt")"

n_ok="$(grep -cE '^OK ' <<<"$doc")"
n_warn="$(grep -cE '^WARN ' <<<"$doc")"
n_fail="$(grep -cE '^FAIL ' <<<"$doc")"
n_skip="$(grep -cE '^SKIPPED ' <<<"$doc")"
summary="$(grep -E '^Summary: ' <<<"$doc")"

(( rc == 1 ))
expect $? "doctor exits 1 when a FAIL was reported (rc=$rc)"
expected_summary="Summary: $n_ok OK, $n_warn WARN, $n_fail FAIL, $n_skip SKIPPED"
if [[ $summary == "$expected_summary" ]]; then
    pass "doctor summary matches the level lines: ${summary:-none}"
else
    fail "doctor summary matches the level lines: got '${summary:-none}', want '$expected_summary'"
fi
(( (n_fail > 0 && rc == 1) || (n_fail == 0 && rc == 0) ))
expect $? "doctor exit code follows the FAIL count"
expect_in "$doc" 'Pi-hole cannot resolve anything via 127.0.0.1:53' \
    "doctor reports the forced DNS failure"
expect_in "$doc" '== Repository ==' "doctor keeps the section header format"
# doctor pads the level to 7 columns; audit and dns-check use their own widths.
grep -qE '^OK {6}present: install\.sh$' <<<"$doc"
expect $? "doctor pads OK to 7 columns"
grep -qE '^FAIL {4}Pi-hole cannot resolve' <<<"$doc"
expect $? "doctor pads FAIL to 7 columns"
grep -qE '^SKIPPED config version: not installed yet$' <<<"$doc"
expect $? "doctor prints SKIPPED without padding"

# --- doctor: JSON mode with a healthy DNS stub ----------------------------------

rc=0
env "${run_env[@]}" bash "$ROOT/scripts/doctor.sh" --json \
    >"$work/doc.json" 2>"$work/doc-json.err" || rc=$?
if command -v jq >/dev/null 2>&1; then
    jout="$(cat "$work/doc.json")"
    jq -e . <<<"$jout" >/dev/null 2>&1
    expect $? "doctor --json emits valid JSON"
    jq -e 'all(.checks[]; has("level") and has("area") and has("check"))' \
        <<<"$jout" >/dev/null 2>&1
    expect $? "doctor --json records level/area/check per check"
    jq -e '
        ([.checks[] | select(.level == "OK")] | length) == .summary.ok and
        ([.checks[] | select(.level == "WARN")] | length) == .summary.warn and
        ([.checks[] | select(.level == "FAIL")] | length) == .summary.fail and
        ([.checks[] | select(.level == "SKIPPED")] | length) == .summary.skipped
    ' <<<"$jout" >/dev/null 2>&1
    expect $? "doctor --json summary matches the check rows"
    jq -e '.exit == (if .summary.fail > 0 then 1 else 0 end)' <<<"$jout" >/dev/null 2>&1
    expect $? "doctor --json exit field follows the FAIL count"
    jexit="$(jq -r '.exit' <<<"$jout")"
    (( rc == jexit ))
    expect $? "doctor --json exit code equals the exit field (rc=$rc)"
    jq -e '[.checks[].check] | any(test("Pi-hole resolves domains via 127.0.0.1:53"))' \
        <<<"$jout" >/dev/null 2>&1
    expect $? "doctor --json ran the healthy DNS check"
else
    pass "jq is missing; doctor JSON assertions skipped"
fi

# --- audit ----------------------------------------------------------------------

rc=0
env "${run_env[@]}" AI_BOX=0 bash "$ROOT/scripts/audit.sh" \
    >"$work/audit.txt" 2>"$work/audit.err" || rc=$?
audit="$(cat "$work/audit.txt")"

a_pass="$(grep -cE '^PASS ' <<<"$audit")"
a_warn="$(grep -cE '^WARN ' <<<"$audit")"
a_fail="$(grep -cE '^FAIL ' <<<"$audit")"
a_summary="$(grep -E '^Summary: ' <<<"$audit")"

a_expected="Summary: $a_pass passed, $a_warn warnings, $a_fail failures"
if [[ $a_summary == "$a_expected" ]]; then
    pass "audit summary matches the level lines: ${a_summary:-none}"
else
    fail "audit summary matches the level lines: got '${a_summary:-none}', want '$a_expected'"
fi
(( (a_fail > 0 && rc == 1) || (a_fail == 0 && rc == 0) ))
expect $? "audit exit code follows the FAIL count"
expect_in "$audit" '== Repository ==' "audit keeps the section header format"
# audit prints levels unpadded, unlike doctor.
grep -qE '^PASS present: install\.sh$' <<<"$audit"
expect $? "audit prints PASS unpadded"
grep -qE '^note CPU supports x86-64-' <<<"$audit"
expect $? "audit prints note lines"

# --- dns-check ------------------------------------------------------------------

rc=0
env "${run_env[@]}" DNS_RESOLV_CONF="$work/resolv.conf" bash "$ROOT/scripts/dns-check.sh" \
    >"$work/dns.txt" 2>"$work/dns.err" || rc=$?
dnst="$(cat "$work/dns.txt")"

(( rc == 0 ))
expect $? "dns-check exits 0 on a healthy chain (rc=$rc)"
d_summary="$(grep -E '^Summary: ' <<<"$dnst")"
if [[ $d_summary == "Summary: 5 OK, 0 WARN, 0 FAIL" ]]; then
    pass "dns-check healthy summary is exact"
else
    fail "dns-check healthy summary: got '${d_summary:-none}'"
fi
grep -qE '^OK {4}points to the local resolver' <<<"$dnst"
expect $? "dns-check pads levels to 5 columns"
expect_not_in "$dnst" 'DNS safety net:' "dns-check shows no emergency help when healthy"

rc=0
env "${run_env[@]}" DNS_RESOLV_CONF="$work/resolv.conf" DIG_FAIL=1 \
    bash "$ROOT/scripts/dns-check.sh" --json \
    >"$work/dns.json" 2>"$work/dns-json.err" || rc=$?
if command -v jq >/dev/null 2>&1; then
    jout="$(cat "$work/dns.json")"
    jq -e '.summary.ok == 3 and .summary.warn == 0 and .summary.fail == 2' \
        <<<"$jout" >/dev/null 2>&1
    expect $? "dns-check --json summary counts the forced failures"
    jq -e '.summary | has("skipped") | not' <<<"$jout" >/dev/null 2>&1
    expect $? "dns-check --json has no skipped field"
    jq -e '.exit == 1' <<<"$jout" >/dev/null 2>&1
    expect $? "dns-check --json exit field is 1"
    jexit="$(jq -r '.exit' <<<"$jout")"
    (( rc == jexit ))
    expect $? "dns-check --json exit code equals the exit field (rc=$rc)"
else
    pass "jq is missing; dns-check JSON assertions skipped"
fi

rc=0
env "${run_env[@]}" DNS_RESOLV_CONF="$work/resolv.conf" DIG_FAIL=1 \
    bash "$ROOT/scripts/dns-check.sh" \
    >"$work/dns-fail.txt" 2>&1 || rc=$?
dnst="$(cat "$work/dns-fail.txt")"

(( rc == 1 ))
expect $? "dns-check exits 1 when a probe fails (rc=$rc)"
expect_in "$dnst" 'DNS safety net:' "dns-check prints the emergency help on failure"

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
