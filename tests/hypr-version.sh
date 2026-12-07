#!/usr/bin/env bash
# The Hyprland version gate for split-monitor-workspaces: accept >= 0.55.0,
# reject older versions and a missing hyprctl.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# Stub hyprctl: prints the JSON that "hyprctl version -j" would print.
stub_dir="$(mktemp -d)"
trap 'rm -rf "$stub_dir"' EXIT
cat >"$stub_dir/hyprctl" <<'EOF'
#!/usr/bin/env bash
[[ -n ${FAKE_HYPRLAND_MISSING:-} ]] && exit 1
printf '{"version":"%s"}\n' "${FAKE_HYPRLAND_VERSION:-}"
EOF
chmod +x "$stub_dir/hyprctl"

# Run the gate in a subshell: it dies on failure, like install.sh does.
gate() {
    local version="$1" missing="${2:-}"
    (
        export PATH="$stub_dir:$PATH"
        export DOTFILES_DIR="$ROOT"
        export FAKE_HYPRLAND_VERSION="$version"
        [[ -n $missing ]] && export FAKE_HYPRLAND_MISSING=1
        # shellcheck source=/dev/null
        source "$ROOT/lib/common.sh"
        require_hypr_version
    ) >/dev/null 2>&1
}

if gate 0.57.2; then
    pass "accepts Hyprland 0.57.2"
else
    fail "rejected 0.57.2"
fi
if gate 0.55.0; then
    pass "accepts the 0.55.0 boundary"
else
    fail "rejected 0.55.0"
fi
if gate 0.54.99; then
    fail "accepted 0.54.99"
else
    pass "rejects 0.54.99"
fi
if gate "" 1; then
    fail "accepted a missing hyprctl"
else
    pass "rejects a missing hyprctl"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
