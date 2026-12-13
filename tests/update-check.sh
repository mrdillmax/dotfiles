#!/usr/bin/env bash
# Update check: exact counts, six-hour cache, --refresh and offline handling.
# The API is stubbed; nothing here touches the network or the real repository.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/modules/control-center/home/.local/bin/dotfiles-update-check.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# A real repository is only used to provide a HEAD sha.
DOTFILES_REPO="$work/repo"
git init -q "$DOTFILES_REPO"
git -C "$DOTFILES_REPO" -c user.email=test@example.test -c user.name=test \
    commit -q --allow-empty -m initial
LOCAL_SHA="$(git -C "$DOTFILES_REPO" rev-parse HEAD)"
REMOTE_SHA="1111111111111111111111111111111111111111"
# Real API responses are compact and carry the commit, tree and parent SHAs on
# one line. The parent is not a valid "latest commit".
TREE_SHA="2222222222222222222222222222222222222222"
PARENT_SHA="3333333333333333333333333333333333333333"
export TREE_SHA PARENT_SHA

cat >"$work/curl" <<'STUB'
#!/bin/sh
out="" hdr="" url="" method=""
while [ $# -gt 0 ]; do
    case "$1" in
        -o) out=$2; shift 2 ;;
        -D) hdr=$2; shift 2 ;;
        -w) shift 2 ;;
        -H) shift 2 ;;
        *) url=$1; shift ;;
    esac
done
printf '%s\n' "$url" >>"$CURL_CALLS"
[ "$STUB_MODE" = offline ] && exit 7

case "$url" in
    *"/commits"*)
        if [ "$STUB_MODE" = not-modified ] && [ -s "$UPDATE_CACHE" ]; then
            printf 'HTTP/2 304\r\nETag: "cached-etag"\r\n\r\n' >"$hdr"
            printf '304'
        else
            printf 'HTTP/2 200\r\nETag: "fresh-etag"\r\n\r\n' >"$hdr"
            printf '[{"sha":"%s","node_id":"abc","commit":{"tree":{"sha":"%s"},"message":"x"},"parents":[{"sha":"%s"}]}]\n' \
                "$REMOTE_SHA" "$TREE_SHA" "$PARENT_SHA" >"$out"
            printf '200'
        fi
        ;;
    *"/compare/"*)
        if [ "$STUB_COMPARE" = 404 ]; then
            printf '{"message":"Not Found"}\n' >"$out"
            printf '404'
        else
            printf '{\n  "ahead_by": %s,\n  "behind_by": %s,\n  "total_commits": 9\n}\n' "$STUB_BEHIND" "$STUB_AHEAD" >"$out"
            printf '200'
        fi
        ;;
    *) printf '500' ;;
esac
STUB
chmod +x "$work/curl"

CURL_BIN="$work/curl"
CURL_CALLS="$work/calls"
UPDATE_CACHE="$work/cache"
STUB_MODE="online"
STUB_BEHIND=3
STUB_AHEAD=0
STUB_COMPARE=200
export CURL_BIN CURL_CALLS UPDATE_CACHE REMOTE_SHA STUB_MODE STUB_BEHIND STUB_AHEAD STUB_COMPARE

run_check() {
    DOTFILES_REPO="$DOTFILES_REPO" GITHUB_REPO="owner/repo" "$CHECK" "$@"
}

: >"$CURL_CALLS"
out="$(run_check)"
if [[ $out == "3 commits behind" ]]; then
    pass "reports the exact behind count"
else
    fail "unexpected output: $out"
fi
if [[ $(wc -l <"$CURL_CALLS") == 2 ]]; then
    pass "latest commit and compare are both requested"
else
    fail "expected 2 API calls, got $(wc -l <"$CURL_CALLS")"
fi

: >"$CURL_CALLS"
out="$(run_check)"
if [[ $out == "3 commits behind" && ! -s $CURL_CALLS ]]; then
    pass "a fresh cache is reused without a request"
else
    fail "cache was not reused (calls: $(wc -l <"$CURL_CALLS"))"
fi

STUB_MODE="not-modified"
: >"$CURL_CALLS"
out="$(run_check --refresh)"
if [[ $out == "3 commits behind" && $(wc -l <"$CURL_CALLS") == 2 ]]; then
    pass "--refresh bypasses the cache and handles 304"
else
    fail "--refresh failed: $out ($(wc -l <"$CURL_CALLS") calls)"
fi

out="$(run_check --json)"
if grep -qE '"status":"behind"' <<<"$out" && grep -qE '"behind":3' <<<"$out" &&
    grep -qE '"local":"[0-9a-f]{40}"' <<<"$out"; then
    pass "--json carries status and count"
else
    fail "--json payload is wrong: $out"
fi

rm -f "$UPDATE_CACHE"
out="$(run_check --json)"
if [[ $out == *"\"remote\":\"$REMOTE_SHA\""* ]]; then
    pass "the latest commit sha is not confused with its tree or parent"
else
    fail "wrong remote sha: $out"
fi

STUB_MODE="online"
STUB_BEHIND=0
STUB_AHEAD=2
rm -f "$UPDATE_CACHE"
out="$(run_check)"
if [[ $out == "2 commits ahead" ]]; then
    pass "reports local commits that GitHub does not have"
else
    fail "unexpected ahead output: $out"
fi

STUB_MODE="online"
STUB_BEHIND=0
STUB_AHEAD=0
REMOTE_SHA="$LOCAL_SHA"
export REMOTE_SHA
rm -f "$UPDATE_CACHE"
out="$(run_check)"
if [[ $out == "up to date" ]]; then
    pass "equal commits are up to date"
else
    fail "unexpected current output: $out"
fi

REMOTE_SHA="1111111111111111111111111111111111111111"
STUB_MODE="online"
STUB_COMPARE=404
export REMOTE_SHA STUB_MODE STUB_COMPARE
rm -f "$UPDATE_CACHE"
out="$(run_check)"
if [[ $out == "local commits not pushed" ]]; then
    pass "an unpushed local commit is named, not called offline"
else
    fail "unexpected unpushed output: $out"
fi

STUB_COMPARE=200
STUB_MODE="offline"
export STUB_MODE STUB_COMPARE
rm -f "$UPDATE_CACHE"
out="$(run_check)"
if [[ $out == "cannot check (offline)" ]]; then
    pass "offline is reported clearly"
else
    fail "unexpected offline output: $out"
fi

# --cached answers from a valid cache only: no requests, and a miss is
# silent with a failing exit so the caller can show "checking…" instead.
STUB_MODE="online"
STUB_BEHIND=3
STUB_AHEAD=0
REMOTE_SHA="1111111111111111111111111111111111111111"
export STUB_MODE STUB_BEHIND STUB_AHEAD REMOTE_SHA

: >"$CURL_CALLS"
rm -f "$UPDATE_CACHE"
if run_check --cached >/dev/null 2>&1; then
    fail "--cached answered with an empty cache"
else
    pass "--cached misses without a cache file"
fi
if [[ -s $CURL_CALLS ]]; then
    fail "--cached made a request on a miss: $(cat "$CURL_CALLS")"
else
    pass "--cached never touches the network on a miss"
fi

run_check >/dev/null
: >"$CURL_CALLS"
out="$(run_check --cached)"
if [[ $out == "3 commits behind" && ! -s $CURL_CALLS ]]; then
    pass "--cached serves a fresh cache without a request"
else
    fail "--cached cache hit wrong: $out (calls: $(cat "$CURL_CALLS"))"
fi

# A stale fetch timestamp invalidates the cache for --cached too.
sed -i 's/^fetched=.*/fetched=0/' "$UPDATE_CACHE"
: >"$CURL_CALLS"
if run_check --cached >/dev/null 2>&1 || [[ -s $CURL_CALLS ]]; then
    fail "--cached served a stale cache"
else
    pass "--cached refuses a stale cache"
fi

# A new local HEAD invalidates a fresh cache: the verdict belongs to another commit.
git -C "$DOTFILES_REPO" -c user.email=test@example.test -c user.name=test \
    commit -q --allow-empty -m second
: >"$CURL_CALLS"
if run_check --cached >/dev/null 2>&1; then
    fail "--cached served a cache from a previous HEAD"
else
    pass "--cached refuses a cache from a previous HEAD"
fi

# The unpushed verdict is cached like any other result, so the Update row
# serves it from the cache instead of checking again on every open.
rm -f "$UPDATE_CACHE"
STUB_COMPARE=404
export STUB_COMPARE
out="$(run_check)"
if [[ $out != "local commits not pushed" ]]; then
    fail "unpushed verdict changed: $out"
fi
: >"$CURL_CALLS"
out="$(run_check --cached)"
if [[ $out == "local commits not pushed" && ! -s $CURL_CALLS ]]; then
    pass "the unpushed verdict is served from the cache"
else
    fail "unpushed cache: $out (calls: $(cat "$CURL_CALLS"))"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
