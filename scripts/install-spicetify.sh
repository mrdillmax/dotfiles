#!/usr/bin/env bash
# Install the Spicetify CLI from the official GitHub release.
#
# The upstream install.sh is deliberately not used: it runs `spicetify update`
# for an existing CLI and installs the Marketplace by default. Both call
# `spicetify config`, which validates `spotify_path`; on a machine where
# Spotify is installed through spotify-launcher but has not been launched yet,
# that path does not exist and the whole install fails. Installing the CLI
# only needs the release archive.
set -uo pipefail

RELEASES="https://github.com/spicetify/cli/releases"
API="https://api.github.com/repos/spicetify/cli/releases/latest"
DEST="$HOME/.spicetify"
DRY_RUN=0
ASSUME_YES=0

# Supply-chain pin: the archive downloaded for this exact tag must match the
# recorded sha256 when the release publishes no checksum asset of its own.
# Bump tag and hashes together when upgrading. Upstream dropped the
# linux-arm64 archive after v2.40.x, so there is nothing to pin for it.
PINNED_TAG="2.46.7"
declare -A PINNED_SHA256=(
    ["linux-amd64"]="be73b8c82c445f0d5425ef6044d5d46330fb7a3413d81031225c71bba55bb3e2"
    ["darwin-amd64"]="8b2556ae0deedbf24f862f5de37a42dc522b5cd87b95a48bc73bed0b90984336"
    ["darwin-arm64"]="02a1ed41a18d4c858b82edf005ef478610274c9d356be728d6c9ee4a3b6f3838"
)

usage() {
    cat <<'EOF'
Usage: install-spicetify.sh [--dry-run] [--yes]

Installs the Spicetify CLI from the official GitHub release into
~/.spicetify. No spicetify commands are run, so the CLI installs even when
Spotify (spotify-launcher) has not been launched and no Spotify path exists
yet. The Marketplace is installed later, after the first Spotify launch.

Options:
  --dry-run   print the release location, change nothing
  --yes       do not ask for confirmation
  -h, --help  this help

No sudo and no system package changes.
EOF
}

die() { printf 'spicetify: %s\n' "$*" >&2; exit 1; }

while (($#)); do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --yes|-y)  ASSUME_YES=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
done

if ((DRY_RUN)); then
    printf ':: [dry-run] download %s/latest and extract into %s\n' "$RELEASES" "$DEST"
    printf ':: [dry-run] verify the download checksum (release asset or pinned sha256) first\n'
    printf ':: [dry-run] no spicetify commands and no Marketplace install\n'
    exit 0
fi

if [[ -x $DEST/spicetify ]]; then
    printf 'ok spicetify already installed: %s\n' "$DEST/spicetify"
    exit 0
fi

command -v curl >/dev/null 2>&1 || die "curl is required"
command -v tar >/dev/null 2>&1 || die "tar is required"
command -v sed >/dev/null 2>&1 || die "sed is required"

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | cut -d' ' -f1
    else
        return 1
    fi
}
command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 ||
    die "sha256sum or shasum is required to verify the download"

if ((!ASSUME_YES)); then
    [[ -t 0 ]] || die "refusing to run without a terminal; pass --yes"
    printf 'Install the Spicetify CLI into %s? [y/N]: ' "$DEST"
    read -r reply || reply=""
    [[ $reply =~ ^[Yy]([Ee][Ss])?$ ]] || die "not installed"
fi

case "$(uname -sm)" in
    "Linux x86_64")  target="linux-amd64" ;;
    "Linux aarch64"|"Linux arm64") target="linux-arm64" ;;
    "Darwin x86_64") target="darwin-amd64" ;;
    "Darwin arm64")  target="darwin-arm64" ;;
    *) die "unsupported platform: $(uname -sm)" ;;
esac

json="$(curl -fsSL "$API")" || die "cannot read the latest release"
tag="$(printf '%s\n' "$json" |
    sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1)"
[[ -n $tag ]] || die "cannot determine the latest version"
tag="${tag#v}"

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

archive="$tmp/spicetify.tar.gz"
url="$RELEASES/download/v$tag/spicetify-$tag-$target.tar.gz"
curl -fsSL "$url" -o "$archive" || die "download failed: $url"

# Verify before extracting: prefer a checksum asset published with the
# release; fall back to the pinned sha256 recorded for PINNED_TAG.
verify_archive() {
    local name candidate sumfile expected actual
    name="$(basename "$url")"

    for candidate in "$name.sha256" checksums.txt SHA256SUMS sha256sums.txt; do
        sumfile="$tmp/$candidate"
        curl -fsSL "$RELEASES/download/v$tag/$candidate" -o "$sumfile" 2>/dev/null || continue
        if [[ $candidate == *.sha256 ]]; then
            expected="$(cut -d' ' -f1 "$sumfile" | head -n1)"
        else
            # Manifest lines are "<sha256>  <filename>"; match the filename
            # field exactly so a longer name sharing our prefix cannot win.
            # Manifest lines are "<sha256>  <filename>"; match the filename
            # field exactly so a longer name sharing our prefix cannot win.
            expected="$(awk -v n="$name" '$2 == n { print $1; exit }' "$sumfile")"
        fi
        rm -f -- "$sumfile"
        [[ -n $expected ]] || continue
        actual="$(sha256_of "$archive")" || die "cannot compute the archive checksum"
        if [[ ${expected,,} != "$actual" ]]; then
            die "checksum mismatch for $name (expected $expected, got $actual)"
        fi
        printf 'ok release checksum verified (%s)\n' "$candidate"
        return 0
    done

    if [[ $tag == "$PINNED_TAG" && -n ${PINNED_SHA256[$target]:-} ]]; then
        expected="${PINNED_SHA256[$target]}"
        actual="$(sha256_of "$archive")" || die "cannot compute the archive checksum"
        if [[ $expected != "$actual" ]]; then
            die "pinned checksum mismatch for $name (expected $expected, got $actual)"
        fi
        printf 'ok pinned checksum verified (v%s %s)\n' "$tag" "$target"
        return 0
    fi

    die "cannot verify the download: the v$tag release publishes no checksum asset and the version is not pinned in this script (pinned: v$PINNED_TAG)"
}
verify_archive

mkdir -p "$DEST"
tar xzf "$archive" -C "$DEST" || die "extract failed"
chmod +x "$DEST/spicetify" || die "cannot make the CLI executable"

[[ -x $DEST/spicetify ]] || die "the archive did not contain the CLI"
printf 'ok spicetify installed: %s\n' "$DEST/spicetify"
printf 'note: launch Spotify once before update/apply; spotify-launcher downloads it on first start\n'
