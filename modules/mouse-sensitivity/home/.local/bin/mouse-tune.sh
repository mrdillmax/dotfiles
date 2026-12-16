#!/usr/bin/env bash
# Interactive pointer (mouse/touchpad) tuner for Hyprland.
#
# Applies changes to the running session immediately (temporary), and can save
# them to hosts/<host>/input.lua in the dotfiles repository. The live
# hyprland.lua is never modified.
#
# Runtime API (Hyprland 0.57 Lua config):
#   hyprctl eval 'hl.config({ input = { sensitivity = -0.3 } })'
#   hyprctl eval 'hl.device({ name = "...", sensitivity = -0.3 })'
set -euo pipefail

# Float conversion and output in printf follow the user locale. Under a
# comma-decimal locale bash rejects "-0.30" and prints "-0,30", which is not
# valid Lua. Keep every number in this script locale-independent.
export LC_NUMERIC=C

DOTFILES_DIR="${DOTFILES_DIR:-}"
HOST_OVERRIDE=""
SHOW_ONLY=0

usage() {
    cat <<'EOF'
Usage: mouse-tune.sh [options]

Options:
  --repo DIR        dotfiles repository (default: autodetect)
  --host desktop|laptop
  --show            print current values and exit (read-only)
  -h, --help        this help

Keys in the live slider:
  Left/Right or -/+   change the value
  f                   toggle fine step (0.01 / 0.05)
  r                   reset this value to the session default
  Enter / q           finish adjusting

Saving writes hosts/<host>/input.lua in the repository (or
~/.config/hypr/input.lua when no repository is found) after showing a diff
and asking for confirmation. Nothing is written without confirmation. The
tuner's settings live in a managed block between markers; hand-written
content outside the block survives, and the first save on a file without
the block asks whether to keep it or replace the file.
EOF
}

while (($#)); do
    case "$1" in
        --repo)   DOTFILES_DIR="${2:?missing value for --repo}"; shift ;;
        --host)   HOST_OVERRIDE="${2:?missing value for --host}"; shift ;;
        --show)   SHOW_ONLY=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "mouse-tune: unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

if [[ -t 1 ]]; then
    C_RESET=$'\033[0m' C_BOLD=$'\033[1m' C_DIM=$'\033[2m'
    C_GREEN=$'\033[32m' C_YELLOW=$'\033[33m' C_RED=$'\033[31m'
else
    C_RESET="" C_BOLD="" C_DIM="" C_GREEN="" C_YELLOW="" C_RED=""
fi

info() { printf '%s::%s %s\n' "$C_BOLD" "$C_RESET" "$*"; }
ok()   { printf '%sok%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%swarning:%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die()  { printf '%serror:%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

have_gum() { command -v gum >/dev/null 2>&1; }

need_hyprland() {
    command -v hyprctl >/dev/null 2>&1 || die "hyprctl not found (is Hyprland installed?)"
    hyprctl version >/dev/null 2>&1 || die "cannot talk to a running Hyprland instance"
}

# ---------------------------------------------------------------- discovery --

detect_repo() {
    local candidate path
    for candidate in "${DOTFILES_DIR:-}" "$HOME/Projects/dotfiles" "$HOME/.dotfiles" "$HOME/dotfiles"; do
        if [[ -n $candidate && -d $candidate/hosts && -d $candidate/modules ]]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done

    path="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    while [[ $path != / ]]; do
        if [[ -d $path/hosts && -d $path/modules ]]; then
            printf '%s\n' "$path"
            return 0
        fi
        path="$(dirname "$path")"
    done
    return 1
}

detect_host() {
    if compgen -G "/sys/class/power_supply/BAT*" >/dev/null 2>&1; then
        printf 'laptop\n'
        return
    fi
    local chassis=""
    if [[ -r /sys/class/dmi/id/chassis_type ]]; then
        chassis="$(cat /sys/class/dmi/id/chassis_type)"
    fi
    case "$chassis" in
        8|9|10|14) printf 'laptop\n' ;;
        *)         printf 'desktop\n' ;;
    esac
}

# ------------------------------------------------------------- hyprctl glue --

get_option() {
    local key="$1" raw
    raw="$(hyprctl getoption "$key" 2>/dev/null || true)"
    [[ -n $raw ]] || return 0
    if grep -q '^no such option' <<<"$raw"; then
        return 0
    fi
    # The value is the first "type: value" line; follow-up lines ("set: ...")
    # are metadata. Keep the first line and drop the type prefix.
    raw="${raw%%$'\n'*}"
    [[ $raw == *": "* ]] || return 0
    raw="${raw#*: }"
    printf '%s\n' "$raw"
}

# Convert getoption output to a plain value (empty string means "unset").
option_value() {
    local value
    value="$(get_option "$1")"
    if [[ $value == "[[EMPTY]]" ]]; then
        value=""
    fi
    printf '%s\n' "$value"
}

apply_input_field() {
    local field="$1" value="$2"
    if ! hyprctl eval "hl.config({ input = { $field = $value } })" >/dev/null 2>&1; then
        warn "failed to apply input:$field=$value"
        return 1
    fi
}

apply_touchpad_field() {
    local field="$1" value="$2"
    if ! hyprctl eval "hl.config({ input = { touchpad = { $field = $value } } })" >/dev/null 2>&1; then
        warn "failed to apply input:touchpad:$field=$value"
        return 1
    fi
}

lua_escape() {
    local value="$1"
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    printf '%s' "$value"
}

apply_device_field() {
    local name="$1" field="$2" value="$3"
    if ! hyprctl eval "hl.device({ name = \"$(lua_escape "$name")\", $field = $value })" >/dev/null 2>&1; then
        warn "failed to apply device '$name' $field=$value"
        return 1
    fi
}

# --------------------------------------------------------------------- math --

num_add() {
    awk -v a="$1" -v b="$2" 'BEGIN { printf "%.2f", a + b }'
}

num_clamp() {
    awk -v v="$1" -v lo="$2" -v hi="$3" 'BEGIN {
        if (v < lo) v = lo
        if (v > hi) v = hi
        printf "%.2f", v
    }'
}

num_normalize() {
    awk -v v="$1" 'BEGIN { printf "%.2f", v }'
}

# A leading space leaves room for the sign of positive values.
format_value() {
    printf '% .2f' "$1"
}

# ----------------------------------------------------------------------- UI --

choose() {
    local title="$1"
    shift
    local items=("$@")

    if have_gum && [[ -t 0 ]]; then
        printf '%s\n' "${items[@]}" | gum choose --header "$title"
        return
    fi

    local i choice
    printf '\n%s\n' "$title" >&2
    for i in "${!items[@]}"; do
        printf '  %2d) %s\n' "$((i + 1))" "${items[$i]}" >&2
    done
    while true; do
        printf 'Select 1-%d: ' "${#items[@]}" >&2
        read -r choice || return 1
        if [[ $choice =~ ^[0-9]+$ ]] && ((choice >= 1 && choice <= ${#items[@]})); then
            printf '%s\n' "${items[$((choice - 1))]}"
            return 0
        fi
        printf 'Invalid selection.\n' >&2
    done
}

confirm() {
    local prompt="$1" default="${2:-no}"

    if have_gum && [[ -t 0 ]]; then
        if [[ $default == yes ]]; then
            gum confirm --default=true "$prompt"
        else
            gum confirm --default=false "$prompt"
        fi
        return $?
    fi

    local reply
    printf '%s [%s]: ' "$prompt" "$([[ $default == yes ]] && echo 'Y/n' || echo 'y/N')"
    read -r reply || true
    reply="${reply:-$default}"
    [[ $reply =~ ^[Yy]([Ee][Ss])?$ ]]
}

# ---------------------------------------------------------------- live edit --

live_adjust() {
    local label="$1" varname="$2" field="$3"
    local min="$4" max="$5" rough="$6" fine="$7" initial="${8:-0}" device="${9:-}"
    local -n value="$varname"
    local fine_mode=0 key rest step

    printf '\n%s%s%s  (←/→ or -/+, f = fine step, r = reset, Enter = done)\n' \
        "$C_BOLD" "$label" "$C_RESET"

    while true; do
        if ((fine_mode)); then step="$fine"; else step="$rough"; fi
        printf '\r\033[K  %s: %s%s%s   [step %s%s]\033[K' \
            "$label" "$C_BOLD" "$(format_value "$value")" "$C_RESET" "$step" \
            "$([[ $fine_mode == 1 ]] && echo ', fine')"

        IFS= read -rsn1 key || { printf '\n'; return 0; }

        if [[ $key == $'\033' ]]; then
            IFS= read -rsn2 -t 0.05 rest || true
            key="ESC$rest"
        fi

        case "$key" in
            'ESC[D'|h|-) value="$(num_add "$value" "-$step")" ;;
            'ESC[C'|l|+|'=') value="$(num_add "$value" "$step")" ;;
            f) fine_mode=$((1 - fine_mode)); continue ;;
            r) value="$initial" ;;
            ''|$'\n'|q|'ESC') break ;;
            *) continue ;;
        esac

        value="$(num_clamp "$value" "$min" "$max")"
        if [[ -n $device ]]; then
            apply_device_field "$device" "$field" "$value" || true
        else
            apply_input_field "$field" "$value" || true
        fi
        SENS_DIRTY=1
    done
    printf '\n'
}

# --------------------------------------------------------------- save/reload --

# Managed-block markers: the tuner owns the content between them and keeps
# everything outside verbatim (hand-written gestures etc. in the shipped
# hosts/<host>/input.lua files).
MANAGED_BEGIN='-- BEGIN mouse-tune.sh managed block (edits inside are overwritten on save)'
MANAGED_END='-- END mouse-tune.sh managed block'

devices_with_settings() {
    local name
    {
        if ((${#DEV_SENS[@]})); then printf '%s\n' "${!DEV_SENS[@]}"; fi
        if ((${#DEV_ACCEL[@]})); then printf '%s\n' "${!DEV_ACCEL[@]}"; fi
        if ((${#DEV_SCROLL[@]})); then printf '%s\n' "${!DEV_SCROLL[@]}"; fi
    } | sed '/^$/d' | sort -u
}

render_state() {
    local name

    printf -- '-- Generated by mouse-tune.sh on %s.\n' "$(date '+%Y-%m-%d %H:%M:%S')"
    printf -- '-- Loaded from hyprland.lua via pcall(dofile, ...).\n\n'
    printf 'hl.config({\n    input = {\n'

    if [[ -n ${SENS:-} ]]; then
        printf '        sensitivity = %s,\n' "$SENS"
    fi
    printf '        follow_mouse = %s,\n' "$FM"
    if [[ -n ${ACCEL:-} ]]; then
        printf '        accel_profile = "%s",\n' "$ACCEL"
    fi
    if [[ -n ${FNA:-} ]]; then
        printf '        force_no_accel = %s,\n' "$FNA"
    fi
    if [[ -n ${SCROLL:-} ]]; then
        printf '        scroll_factor = %s,\n' "$SCROLL"
    fi
    if ((SHOW_TOUCHPAD)); then
        printf '        touchpad = {\n'
        [[ -n ${TP_NAT:-} ]] && printf '            natural_scroll = %s,\n' "$TP_NAT"
        [[ -n ${TP_TAP:-} ]] && printf '            tap_to_click = %s,\n' "$TP_TAP"
        [[ -n ${TP_DWT:-} ]] && printf '            disable_while_typing = %s,\n' "$TP_DWT"
        printf '        },\n'
    fi
    printf '    },\n})\n'
    # Gesture keys are written only when the gesture menu was used this
    # session: the shipped files carry hand-written gesture config outside
    # the managed block, and an untouched save must not override it.
    if ((GESTURES_DIRTY)); then
        printf '\nhl.config({\n    gestures = {\n'
        printf '        workspace_swipe = %s,\n' "$GSWIPE"
        printf '        workspace_swipe_fingers = %s,\n' "$GFINGERS"
        printf '        workspace_swipe_distance = %s,\n' "$GDISTANCE"
        printf '        workspace_swipe_cancel_ratio = %s,\n' "$GCANCEL"
        printf '        workspace_swipe_min_speed_to_force = %s,\n' "$GMINSPEED"
        printf '    },\n})\n'
    fi

    while IFS= read -r name; do
        [[ -n $name ]] || continue
        printf '\nhl.device({\n    name = "%s",\n' "$(lua_escape "$name")"
        [[ -n ${DEV_SENS[$name]:-} ]] && printf '    sensitivity = %s,\n' "${DEV_SENS[$name]}"
        [[ -n ${DEV_ACCEL[$name]:-} ]] && printf '    accel_profile = "%s",\n' "${DEV_ACCEL[$name]}"
        [[ -n ${DEV_SCROLL[$name]:-} ]] && printf '    scroll_factor = %s,\n' "${DEV_SCROLL[$name]}"
        printf '})\n'
    done < <(devices_with_settings)
}

backup_file() {
    local target="$1" label="$2" stamp dir
    stamp="$(date +%Y-%m-%d_%H%M%S)"
    dir="$HOME/.dotfiles-backup/$stamp"
    mkdir -p "$dir/$(dirname "$label")"
    cp -a -- "$target" "$dir/$label"
    printf '%s\n' "$dir/$label"
}

# Replace the managed block in $1 with the contents of $2 on stdout; the
# content outside the block is preserved verbatim. Expects well-formed input
# (exactly one BEGIN and one END marker, each on its own line, BEGIN first);
# the caller validates that. Marker lines must match exactly: an indented or
# decorated marker is ordinary content, not a boundary.
replace_managed_block() {
    local target="$1" region="$2"
    awk -v region="$region" -v b="$MANAGED_BEGIN" -v e="$MANAGED_END" '
        !done && $0 == b {
            while ((getline line < region) > 0) print line
            close(region)
            done = 1
            inside = 1
            next
        }
        inside && $0 == e { inside = 0; next }
        !inside { print }
    ' "$target"
}

# The file save_state writes: hosts/<host>/input.lua in the repository when
# one is found, else the live config copy. Seeding and saving must agree on
# the path.
target_file() {
    local repo
    repo="$(detect_repo || true)"
    if [[ -n $repo ]]; then
        printf '%s\n' "$repo/hosts/$HOST/input.lua"
    else
        printf '%s\n' "$HOME/.config/hypr/input.lua"
    fi
}

# Every save regenerates the managed block from the DEV_* arrays, so a save
# that never opens the device menu would drop the hl.device blocks an earlier
# session wrote. Seed the arrays from the managed block of the target file at
# startup: an untouched save keeps the per-device overrides, while "Reset this
# device" (or "Reset to session defaults") unsets them and the save drops the
# blocks. Only the managed block is parsed; hand-written hl.device content
# outside the markers is preserved verbatim and must not be copied into the
# block. The parser covers the multi-line hl.device format render_state
# writes; anything else inside the block is ignored.
seed_device_overrides() {
    local target name sens accel scroll
    target="$(target_file)"
    [[ -f $target ]] || return 0

    while IFS=$'\037' read -r name sens accel scroll; do
        [[ -n $name ]] || continue
        # Undo lua_escape (\" then \\); render_state re-escapes on write.
        name="${name//\\\"/\"}"
        name="${name//\\\\/\\}"
        accel="${accel//\\\"/\"}"
        accel="${accel//\\\\/\\}"
        [[ -n $sens ]] && DEV_SENS[$name]="$sens"
        [[ -n $accel ]] && DEV_ACCEL[$name]="$accel"
        [[ -n $scroll ]] && DEV_SCROLL[$name]="$scroll"
    done < <(awk -v b="$MANAGED_BEGIN" -v e="$MANAGED_END" '
        $0 == b { inblock = 1; next }
        $0 == e { inblock = 0; next }
        !inblock { next }
        /^hl\.device\(\{$/ { indev = 1; name = ""; sens = ""; accel = ""; scroll = ""; next }
        indev && /^\}\)$/ { printf "%s\037%s\037%s\037%s\n", name, sens, accel, scroll; indev = 0; next }
        !indev { next }
        /^    name = "/ {
            v = $0
            sub(/^    name = "/, "", v)
            sub(/",$/, "", v)
            name = v
            next
        }
        /^    sensitivity = / {
            v = $0
            sub(/^    sensitivity = /, "", v)
            sub(/,$/, "", v)
            sens = v
            next
        }
        /^    accel_profile = "/ {
            v = $0
            sub(/^    accel_profile = "/, "", v)
            sub(/",$/, "", v)
            accel = v
            next
        }
        /^    scroll_factor = / {
            v = $0
            sub(/^    scroll_factor = /, "", v)
            sub(/,$/, "", v)
            scroll = v
            next
        }
    ' "$target")
}

save_state() {
    local host target tmp region diff_out backup dest install_copy=0
    local begins ends choice begin_line=0 end_line=0

    host="$HOST"
    target="$(target_file)"

    if [[ -z ${SENS:-}${ACCEL:-}${FNA:-}${SCROLL:-} ]] && ! ((SHOW_TOUCHPAD)) && (($(devices_with_settings | wc -l) == 0)); then
        warn "nothing to save"
        return 0
    fi

    region="$(mktemp)"
    {
        printf '%s\n' "$MANAGED_BEGIN"
        render_state
        printf '%s\n' "$MANAGED_END"
    } >"$region"

    tmp="$(mktemp)"
    if [[ ! -f $target ]]; then
        cp -- "$region" "$tmp"
    else
        begins="$(grep -cxF -- "$MANAGED_BEGIN" "$target" || true)"
        ends="$(grep -cxF -- "$MANAGED_END" "$target" || true)"
        if ((begins == 1 && ends == 1)); then
            begin_line="$(grep -nxF -- "$MANAGED_BEGIN" "$target" | cut -d: -f1)"
            end_line="$(grep -nxF -- "$MANAGED_END" "$target" | cut -d: -f1)"
        fi
        if ((begins == 1 && ends == 1 && begin_line < end_line)); then
            replace_managed_block "$target" "$region" >"$tmp"
        elif ((begins == 0 && ends == 0)); then
            choice="$(choose "hosts/$host/input.lua has content the tuner did not generate" \
                "Keep it and append the tuner block (default)" \
                "Replace the whole file (hand-written content is lost)")" || {
                warn "not saved"
                rm -f -- "$tmp" "$region"
                return 1
            }
            case "$choice" in
                Replace*) cp -- "$region" "$tmp" ;;
                *)       { cat -- "$target"; printf '\n'; cat -- "$region"; } >"$tmp" ;;
            esac
        else
            warn "$target has malformed managed markers (begin=$begins at line $begin_line, end=$ends at line $end_line); fix it by hand"
            rm -f -- "$tmp" "$region"
            return 1
        fi
    fi
    rm -f -- "$region"

    printf '\n'
    info "Target: $target"
    if [[ -f $target ]]; then
        if cmp -s -- "$tmp" "$target"; then
            ok "file is already up to date"
            rm -f -- "$tmp"
            return 0
        fi
        diff_out="$(diff -u -- "$target" "$tmp" || true)"
        printf '%s\n' "$diff_out"
    else
        printf '%s\n' "${C_DIM}(new file)${C_RESET}"
        sed 's/^/  /' "$tmp"
    fi

    if ! confirm "Write this configuration?" no; then
        warn "not saved"
        rm -f -- "$tmp"
        return 1
    fi

    if [[ -f $target ]]; then
        backup="$(backup_file "$target" "${target#"$HOME"/}")"
        ok "backup: $backup"
    fi

    mkdir -p "$(dirname "$target")"
    install -m 0644 -- "$tmp" "$target"
    ok "saved $target"

    dest="$HOME/.config/hypr/input.lua"
    if [[ "$(readlink -f -- "$target")" != "$(readlink -f -- "$dest" 2>/dev/null || printf '%s' "$dest")" ]] \
        && [[ -f $dest || -d $(dirname "$dest") ]]; then
        if confirm "Also install it as ~/.config/hypr/input.lua?" yes; then
            if [[ -f $dest ]]; then
                backup="$(backup_file "$dest" "config/hypr/input.lua")"
                ok "backup: $backup"
            fi
            install -m 0644 -- "$tmp" "$dest"
            ok "installed $dest"
            install_copy=1
        fi
    fi

    rm -f -- "$tmp"

    if ((install_copy)) && confirm "Reload Hyprland to apply the saved file?" no; then
        hyprctl reload >/dev/null
        ok "Hyprland reloaded"
    fi
}

# ------------------------------------------------------------------ presets --

apply_preset() {
    local choice
    choice="$(choose "Sensitivity preset" \
        "Low (-0.60)" \
        "Medium (-0.30)" \
        "High (+0.20)" \
        "My current session value (${SENS_INIT})")" || return 0

    case "$choice" in
        Low*)    SENS="-0.60" ;;
        Medium*) SENS="-0.30" ;;
        High*)   SENS="0.20" ;;
        My*)     SENS="$SENS_INIT" ;;
        *)       return 0 ;;
    esac

    SENS="$(num_clamp "$SENS" -1 1)"
    apply_input_field sensitivity "$SENS" || true
    ok "sensitivity = $SENS (temporary until saved)"
}

# ------------------------------------------------------------- touchpad/dev --

touchpad_present() {
    if [[ $HOST == laptop ]]; then
        return 0
    fi
    hyprctl devices -j 2>/dev/null | jq -e '(.touch // []) | length > 0' >/dev/null 2>&1 && return 0
    grep -qi 'touchpad\|synaptics\|elan' <<< "$(hyprctl devices -j 2>/dev/null | jq -r '.mice[]?.name' 2>/dev/null)" && return 0
    return 1
}

pointer_devices() {
    hyprctl devices -j 2>/dev/null | jq -r '.mice[]?.name' 2>/dev/null || true
}

toggle_bool() {
    local label="$1" varname="$2" apply_fn="$3" field="$4"
    local -n value="$varname"
    local next
    if [[ $value == true ]]; then next=false; else next=true; fi
    value="$next"
    "$apply_fn" "$field" "$value" || true
    ok "$label = $value"
}

apply_gestures() {
    local lua
    # Any gesture change marks the gesture keys for the saved managed block.
    GESTURES_DIRTY=1
    lua="hl.config({ gestures = { workspace_swipe_distance = $GDISTANCE, workspace_swipe_cancel_ratio = $GCANCEL, workspace_swipe_min_speed_to_force = $GMINSPEED } })"
    lua+="; if _dotfiles_ws_gesture then _dotfiles_ws_gesture:set_enabled(false) end"
    if [[ $GSWIPE == true ]]; then
        lua+="; _dotfiles_ws_gesture = hl.gesture({ fingers = $GFINGERS, direction = \"horizontal\", action = \"workspace\" })"
    fi
    hyprctl eval "$lua" >/dev/null 2>&1 || warn "failed to apply gesture settings"
}

touchpad_menu() {
    local choice
    while true; do
        choice="$(choose "Touchpad settings" \
            "natural_scroll: $TP_NAT" \
            "tap_to_click: $TP_TAP" \
            "disable_while_typing: $TP_DWT" \
            "workspace_swipe: $GSWIPE" \
            "swipe_fingers: $GFINGERS" \
            "swipe_distance: $GDISTANCE" \
            "swipe_cancel_ratio: $GCANCEL" \
            "swipe_min_speed: $GMINSPEED" \
            "Back")" || return 0

        case "$choice" in
            natural_scroll*)       toggle_bool natural_scroll TP_NAT apply_touchpad_field natural_scroll ;;
            tap_to_click*)         toggle_bool tap_to_click TP_TAP apply_touchpad_field tap_to_click ;;
            disable_while_typing*) toggle_bool disable_while_typing TP_DWT apply_touchpad_field disable_while_typing ;;
            workspace_swipe*)
                if [[ $GSWIPE == true ]]; then GSWIPE=false; else GSWIPE=true; fi
                apply_gestures
                ok "workspace_swipe = $GSWIPE"
                ;;
            swipe_fingers*)
                case "$GFINGERS" in 3) GFINGERS=4 ;; *) GFINGERS=3 ;; esac
                apply_gestures
                ok "swipe_fingers = $GFINGERS"
                ;;
            swipe_distance*)
                case "$GDISTANCE" in 200) GDISTANCE=300 ;; 300) GDISTANCE=400 ;; 400) GDISTANCE=500 ;; *) GDISTANCE=200 ;; esac
                apply_gestures
                ok "swipe_distance = $GDISTANCE"
                ;;
            swipe_cancel_ratio*)
                case "$GCANCEL" in 0.3) GCANCEL=0.5 ;; 0.5) GCANCEL=0.7 ;; *) GCANCEL=0.3 ;; esac
                apply_gestures
                ok "swipe_cancel_ratio = $GCANCEL"
                ;;
            swipe_min_speed*)
                case "$GMINSPEED" in 0) GMINSPEED=5 ;; 5) GMINSPEED=10 ;; *) GMINSPEED=0 ;; esac
                apply_gestures
                ok "swipe_min_speed = $GMINSPEED"
                ;;
            Back*)                 return 0 ;;
        esac
    done
}

device_menu() {
    local devices=() name choice field value
    mapfile -t devices < <(pointer_devices)

    if ((${#devices[@]} == 0)); then
        warn "no pointer devices reported by Hyprland"
        return 0
    fi

    name="$(choose "Pointer device" "${devices[@]}" "Back")" || return 0
    [[ $name == Back ]] && return 0

    while true; do
        choice="$(choose "Device: $name" \
            "sensitivity: ${DEV_SENS[$name]:-default}" \
            "accel_profile: ${DEV_ACCEL[$name]:-default}" \
            "scroll_factor: ${DEV_SCROLL[$name]:-default}" \
            "Reset this device" \
            "Back")" || return 0

        case "$choice" in
            sensitivity:*)
                DEV_SENS[$name]="$(num_normalize "${DEV_SENS[$name]:-0}")"
                live_adjust "sensitivity" "DEV_SENS[$name]" "sensitivity" -1 1 0.05 0.01 0 "$name"
                ok "$name sensitivity = ${DEV_SENS[$name]}"
                ;;
            accel_profile:*)
                field="$(choose "Acceleration profile for $name" flat adaptive default)" || continue
                if [[ $field == default ]]; then
                    DEV_ACCEL[$name]=""
                    apply_device_field "$name" accel_profile '""' || true
                else
                    DEV_ACCEL[$name]="$field"
                    apply_device_field "$name" accel_profile "\"$field\"" || true
                fi
                ok "$name accel_profile = ${DEV_ACCEL[$name]:-default}"
                ;;
            scroll_factor:*)
                DEV_SCROLL[$name]="$(num_normalize "${DEV_SCROLL[$name]:-1}")"
                live_adjust "scroll_factor" "DEV_SCROLL[$name]" "scroll_factor" 0.1 3 0.1 0.05 1 "$name"
                ok "$name scroll_factor = ${DEV_SCROLL[$name]}"
                ;;
            Reset*)
                unset 'DEV_SENS[$name]' 'DEV_ACCEL[$name]' 'DEV_SCROLL[$name]' 2>/dev/null || true
                apply_device_field "$name" sensitivity 0 || true
                apply_device_field "$name" accel_profile '""' || true
                apply_device_field "$name" scroll_factor 1 || true
                ok "reset overrides for $name"
                ;;
            Back*) return 0 ;;
        esac
    done
}

# --------------------------------------------------------------------- reset --

reset_live() {
    SENS="$SENS_INIT"
    ACCEL="$ACCEL_INIT"
    FNA="$FNA_INIT"
    SCROLL="$SCROLL_INIT"
    FM="$FM_INIT"
    if ((SHOW_TOUCHPAD)); then
        TP_NAT="$TP_NAT_INIT"
        TP_TAP="$TP_TAP_INIT"
        TP_DWT="$TP_DWT_INIT"
    fi

    apply_input_field sensitivity "$SENS" || true
    if [[ -n $ACCEL ]]; then
        apply_input_field accel_profile "\"$ACCEL\"" || true
    else
        apply_input_field accel_profile '""' || true
    fi
    apply_input_field force_no_accel "$FNA" || true
    apply_input_field scroll_factor "$SCROLL" || true
    apply_input_field follow_mouse "$FM" || true
    if ((SHOW_TOUCHPAD)); then
        apply_touchpad_field natural_scroll "$TP_NAT" || true
        apply_touchpad_field tap_to_click "$TP_TAP" || true
        apply_touchpad_field disable_while_typing "$TP_DWT" || true
    fi

    local name
    while IFS= read -r name; do
        [[ -n $name ]] || continue
        apply_device_field "$name" sensitivity 0 || true
        apply_device_field "$name" accel_profile '""' || true
        apply_device_field "$name" scroll_factor 1 || true
    done < <(devices_with_settings)

    DEV_SENS=()
    DEV_ACCEL=()
    DEV_SCROLL=()
    ok "restored the session defaults"
}

# ---------------------------------------------------------------------- main --

# Keep the script sourceable for behavior tests; only execute as a program.
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
    return 0
fi

need_hyprland

HOST="${HOST_OVERRIDE:-$(detect_host)}"
SHOW_TOUCHPAD=0
if touchpad_present; then
    SHOW_TOUCHPAD=1
fi

SENS_INIT="$(option_value input:sensitivity)"
SENS_INIT="${SENS_INIT:-0}"
SENS_INIT="$(num_normalize "$SENS_INIT")"

ACCEL_INIT="$(option_value input:accel_profile)"
FNA_INIT="$(option_value input:force_no_accel)"
FNA_INIT="${FNA_INIT:-false}"
SCROLL_INIT="$(option_value input:scroll_factor)"
SCROLL_INIT="${SCROLL_INIT:-1}"
SCROLL_INIT="$(num_normalize "$SCROLL_INIT")"

FM_INIT="$(option_value input:follow_mouse)"
FM_INIT="${FM_INIT:-1}"

TP_NAT_INIT="$(option_value input:touchpad:natural_scroll)"
TP_NAT_INIT="${TP_NAT_INIT:-false}"
TP_TAP_INIT="$(option_value input:touchpad:tap-to-click)"
TP_TAP_INIT="${TP_TAP_INIT:-true}"
TP_DWT_INIT="$(option_value input:touchpad:disable_while_typing)"
TP_DWT_INIT="${TP_DWT_INIT:-true}"
GSWIPE=true
GFINGERS=3
GDISTANCE=300
GCANCEL=0.5
GMINSPEED=5

SENS="$SENS_INIT"
ACCEL="$ACCEL_INIT"
FNA="$FNA_INIT"
SCROLL="$SCROLL_INIT"
FM="$FM_INIT"
TP_NAT="$TP_NAT_INIT"
TP_TAP="$TP_TAP_INIT"
TP_DWT="$TP_DWT_INIT"
SENS_DIRTY=0
GESTURES_DIRTY=0

declare -A DEV_SENS=()
declare -A DEV_ACCEL=()
declare -A DEV_SCROLL=()
# Carry the per-device overrides of previous sessions into this one, so an
# untouched save keeps the hl.device blocks the managed block already holds.
seed_device_overrides

if ((SHOW_ONLY)); then
    printf 'host:            %s\n' "$HOST"
    printf 'sensitivity:     %s\n' "$SENS"
    printf 'accel_profile:   %s\n' "${ACCEL:-<default>}"
    printf 'force_no_accel:  %s\n' "$FNA"
    printf 'scroll_factor:   %s\n' "$SCROLL"
    printf 'follow_mouse:    %s\n' "$FM"
    printf 'touchpad:        %s\n' "$([[ $SHOW_TOUCHPAD == 1 ]] && echo present || echo absent)"
    if ((SHOW_TOUCHPAD)); then
        printf '  natural_scroll:       %s\n' "$TP_NAT"
        printf '  tap_to_click:         %s\n' "$TP_TAP"
        printf '  disable_while_typing: %s\n' "$TP_DWT"
    fi
    printf 'pointer devices:\n'
    pointer_devices | sed 's/^/  /'
    exit 0
fi

if [[ ! -t 0 ]]; then
    die "this tuner needs an interactive terminal (try --show for a read-only report)"
fi

printf '%sMouse and touchpad tuner%s\n' "$C_BOLD" "$C_RESET"
printf 'Host: %s   GPU session: Hyprland %s\n' "$HOST" "$(hyprctl version | sed -n 's/^Hyprland \([^ ]*\).*/\1/p' | head -n1)"
printf '%sChanges are applied immediately and are temporary until you choose Save.%s\n' "$C_DIM" "$C_RESET"

while true; do
    choice="$(choose "What do you want to tune?" \
        "Sensitivity (live): $SENS" \
        "Acceleration profile: ${ACCEL:-default}" \
        "Force no acceleration: $FNA" \
        "Scroll factor (live): $SCROLL" \
        "Focus follows mouse: $FM" \
        "Per-device settings" \
        "$([[ $SHOW_TOUCHPAD == 1 ]] && echo 'Touchpad settings' || echo 'Touchpad settings (not detected)')" \
        "Presets" \
        "Save configuration" \
        "Reset to session defaults" \
        "Quit")" || break

    case "$choice" in
        Sensitivity*)
            live_adjust "sensitivity" SENS "sensitivity" -1 1 0.05 0.01 "$SENS_INIT"
            ;;
        Acceleration*)
            value="$(choose "Acceleration profile" flat adaptive default)" || continue
            if [[ $value == default ]]; then
                ACCEL=""
                apply_input_field accel_profile '""' || true
            else
                ACCEL="$value"
                apply_input_field accel_profile "\"$value\"" || true
            fi
            ok "accel_profile = ${ACCEL:-default}"
            ;;
        Force*)
            if [[ $FNA == true ]]; then FNA=false; else FNA=true; fi
            apply_input_field force_no_accel "$FNA" || true
            ok "force_no_accel = $FNA"
            ;;
        Scroll*)
            live_adjust "scroll_factor" SCROLL "scroll_factor" 0.1 3 0.1 0.05 "$SCROLL_INIT"
            ;;
        Focus*)
            value="$(choose "Focus follows mouse" \
                "0 - Off (cursor movement never changes focus)" \
                "1 - Always (the window under the cursor gets focus)" \
                "2 - Detached (clicking moves keyboard focus to the window)" \
                "3 - Separate (clicking does not move keyboard focus)")" || continue
            [[ -n $value ]] || continue
            FM="${value%% *}"
            apply_input_field follow_mouse "$FM" || true
            ok "follow_mouse = $FM (temporary until saved)"
            ;;
        Per-device*)
            device_menu
            ;;
        Touchpad*)
            if ((SHOW_TOUCHPAD)); then
                touchpad_menu
            else
                warn "no touchpad detected on this host"
            fi
            ;;
        Presets*)
            apply_preset
            ;;
        Save*)
            save_state || true
            ;;
        Reset*)
            if confirm "Restore the values that were active when the tuner started?" no; then
                reset_live
            fi
            ;;
        Quit*)
            if ((SENS_DIRTY)); then
                if confirm "Restore the session defaults before quitting?" no; then
                    reset_live
                fi
            fi
            break
            ;;
    esac
done

exit 0
