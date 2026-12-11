#!/usr/bin/env bash
# install-spicetify.sh: checksum verification before extraction.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/scripts/install-spicetify.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/pkg/spicetify"
printf '#!/bin/sh\necho stub\n' >"$work/pkg/spicetify/spicetify"

# A real minimal tarball so the extract stage can succeed, plus its sha256.
tar czf "$work/fake.tar.gz" -C "$work/pkg" spicetify
fakehash="$(sha256sum "$work/fake.tar.gz" | cut -d' ' -f1)"

# The script picks its target from uname -sm exactly like this case.
case "$(uname -sm)" in
    "Linux x86_64") target="linux-amd64" ;;
    "Linux aarch64"|"Linux arm64") target="linux-arm64" ;;
    "Darwin x86_64") target="darwin-amd64" ;;
    "Darwin arm64") target="darwin-arm64" ;;
    *) target="" ;;
esac

# Manifest the curl stub serves for checksums.txt: "<sha256>  <filename>".
printf '%s  spicetify-2.46.7-%s.tar.gz\n' "$fakehash" "$target" \
    >"$work/fake.tar.gz.sha256"

# Test copy of the script with the pin table reduced to the current target
# and the fake tarball's hash, so the test stays offline and arch-independent.
sed -e "/^declare -A PINNED_SHA256=(/,/^)/c\\
declare -A PINNED_SHA256=(\\
    [\"$target\"]=\"$fakehash\"\\
)" "$HELPER" >"$work/install.sh"
if ! grep -q "\[\"$target\"\]=\"$fakehash\"" "$work/install.sh"; then
    fail "could not rewrite the pin table for $target"
    printf '\ninstall-spicetify.sh: %d passed, %d failed\n' "$PASS" "$FAIL"
    exit 1
fi

# curl stub (POSIX sh): serves the release JSON, the fake tarball and, when
# CHECKSUM_ASSET=1, a checksums.txt manifest naming the fake tarball.
cat >"$work/bin/curl" <<EOF
#!/bin/sh
url=""
out=""
next_is_out=0
for a in "\$@"; do
    if [ "\$next_is_out" = 1 ]; then
        out="\$a"
        next_is_out=0
        continue
    fi
    case "\$a" in
        -o|--output) next_is_out=1 ;;
        http*) url="\$a" ;;
    esac
done
deliver() {
    if [ -n "\$out" ]; then cat >"\$out"; else cat; fi
}
case "\$url" in
    *api.github.com*)
        printf '{"tag_name": "v2.46.7", "assets": []}\n' | deliver ;;
    *.tar.gz)
        deliver <"$work/fake.tar.gz" ;;
    *checksums.txt)
        if [ "\${CHECKSUM_ASSET:-0}" = 1 ]; then
            deliver <"$work/fake.tar.gz.sha256"
        else
            exit 22
        fi ;;
    *) exit 22 ;;
esac
EOF
chmod +x "$work/bin/curl"

run_helper() {
    local home="$1"
    shift
    PATH="$work/bin:$PATH" HOME="$home" CHECKSUM_ASSET="${CHECKSUM_ASSET:-0}" \
        bash "$work/install.sh" --yes "$@" 2>&1
}

# --- 1. Pinned hash matches: install succeeds.
out="$(run_helper "$work/h1")"
if grep -q "pinned checksum verified" <<<"$out" && [[ -x $work/h1/.spicetify/spicetify ]]; then
    pass "matching pinned checksum installs the CLI"
else
    fail "pinned happy path: $(tr '\n' '|' <<<"$out")"
fi

# --- 2. Pinned hash wrong: die before extracting, no CLI on disk.
sed -i "s|\[\"$target\"\]=\"$fakehash\"|[\"$target\"]=$(printf '0%.0s' {1..64})|" "$work/install.sh"
out="$(run_helper "$work/h2")"
if grep -q "pinned checksum mismatch" <<<"$out" && [[ ! -e $work/h2/.spicetify/spicetify ]]; then
    pass "mismatching pinned checksum aborts before extraction"
else
    fail "pinned mismatch: $(tr '\n' '|' <<<"$out")"
fi

# --- 3. Release checksum asset wins over a wrong pin.
CHECKSUM_ASSET=1
out="$(run_helper "$work/h3")"
CHECKSUM_ASSET=0
if grep -q "release checksum verified" <<<"$out" && [[ -x $work/h3/.spicetify/spicetify ]]; then
    pass "release checksum asset is preferred and verified"
else
    fail "checksum asset: $(tr '\n' '|' <<<"$out")"
fi

# --- 4. A manifest line whose filename merely extends ours must not win:
# substring matching would pair our archive with the longer line's hash.
printf 'dead%s  spicetify-2.46.7-%s.tar.gz.bak\n%s  spicetify-2.46.7-%s.tar.gz\n' \
    "$(printf '0%.0s' {1..64})" "$target" "$fakehash" "$target" \
    >"$work/fake.tar.gz.sha256"
CHECKSUM_ASSET=1
out="$(run_helper "$work/h4")"
CHECKSUM_ASSET=0
if grep -q "release checksum verified" <<<"$out" && [[ -x $work/h4/.spicetify/spicetify ]]; then
    pass "manifest filename match is exact"
else
    fail "manifest prefix trap: $(tr '\n' '|' <<<"$out")"
fi

# --- 5. Unpinned version with no checksum asset: die, never extract.
sed -i 's/"tag_name": "v2.46.7"/"tag_name": "v9.9.9"/' "$work/bin/curl"
sed -i "s/PINNED_TAG=\"2.46.7\"/PINNED_TAG=\"2.46.6\"/" "$work/install.sh"
out="$(run_helper "$work/h5")"
if grep -q "cannot verify the download" <<<"$out" && [[ ! -e $work/h5/.spicetify/spicetify ]]; then
    pass "unverifiable version aborts instead of extracting"
else
    fail "unpinned: $(tr '\n' '|' <<<"$out")"
fi

printf '\ninstall-spicetify.sh: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
