#!/usr/bin/env bash
# Secondary clipboard buffer: one independent slot next to the system
# clipboard. `copy` stores the primary selection (like Ctrl+C on X11);
# `paste` puts the slot into the clipboard, types Ctrl+V, and drops the
# pasted item from the cliphist history so it never shows in the SUPER+V
# menu. The slot survives reboots: one file under the state dir.
set -uo pipefail

: "${HOME:?HOME is not set}"
STATE_DIR="${STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/secondary-clipboard}"
SLOT="$STATE_DIR/slot"

case "${1:-}" in
    copy)
        content="$(wl-paste --primary --no-newline)" || exit 1
        # An empty selection must not wipe the buffer: keep the old slot.
        [[ -n $content ]] || exit 0
        mkdir -p "$STATE_DIR"
        printf '%s' "$content" >"$SLOT"
        ;;
    paste)
        [[ -s $SLOT ]] || exit 0
        wl-copy --type text/plain <"$SLOT"
        # In terminals Ctrl+V is not paste (Ctrl+Shift+V is); a known limit.
        wtype -M ctrl v -m ctrl
        # The cliphist store watcher (autostart) ingests the new clipboard
        # item asynchronously. Wait for it, then delete the newest entry —
        # dedupe re-inserts a re-copied item as newest, so head -1 is the
        # item we just pasted. A copy landing inside this window would be
        # deleted instead; accepted residual race.
        sleep 0.3
        if command -v cliphist >/dev/null 2>&1; then
            cliphist list | head -1 | cliphist delete
        fi
        ;;
    *)
        printf 'Usage: %s {copy|paste}\n' "$(basename "$0")" >&2
        exit 2
        ;;
esac
