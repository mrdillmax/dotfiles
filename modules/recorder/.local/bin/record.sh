#!/usr/bin/env bash
# Screen recorder built on wf-recorder.
#
# Settings live in ~/.config/dotfiles/record.conf (written by the control
# center): capture mode, audio mode, frame rate and an optional output
# directory. The control center rewrites the keys it manages and keeps the
# other lines, so a hand-set NO_DMABUF survives a settings save.
#
# Usage: record.sh start|stop|toggle|status
#
# CAPTURE MODES: region, monitor, window.
# Changing a mode here requires the same change in
# dotfiles-control-center (record_page function). The three files that
# share this enum are:
#   modules/recorder/.local/bin/record.sh
#   modules/control-center/.local/bin/dotfiles-control-center
#   tests/record.sh
set -uo pipefail

die() { printf 'record: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
# State files live in a private 0700 directory. With the /tmp fallback another
# local user could pre-create or symlink a predictable path; the name stays
# deterministic because start/stop coordinate through it, and a directory we
# do not own is refused instead of written through.
RUNTIME_DIR="$RUNTIME/dotfiles-record.d"
mkdir -m 700 -- "$RUNTIME_DIR" 2>/dev/null || true
[[ -d $RUNTIME_DIR && -O $RUNTIME_DIR ]] || die "cannot use $RUNTIME_DIR (missing or foreign)"
PID_FILE="$RUNTIME_DIR/pid"
LOG_FILE="$RUNTIME_DIR/log"
COMBO_FILE="$RUNTIME_DIR/combo"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/record.conf"

MODE=region
AUDIO=system
FPS=60
NO_DMABUF=0
OUTPUT=""

notify() {
    if have notify-send; then
        notify-send -a "Recorder" "$*" >/dev/null 2>&1 || true
    else
        printf '%s\n' "$*"
    fi
}

load_config() {
    [[ -r $CONFIG ]] || return 0
    local key value
    while IFS='=' read -r key value; do
        case "$key" in
            MODE)      MODE="$value" ;;
            AUDIO)     AUDIO="$value" ;;
            FPS)       FPS="$value" ;;
            NO_DMABUF) NO_DMABUF="$value" ;;
            OUTPUT)    OUTPUT="$value" ;;
        esac
    done <"$CONFIG"
}

videos_dir() {
    local dir=""
    if [[ -n ${XDG_VIDEOS_DIR:-} ]] && [[ ${XDG_VIDEOS_DIR} != "$HOME" ]]; then
        printf '%s' "$XDG_VIDEOS_DIR"
        return 0
    fi
    if have xdg-user-dir; then
        dir="$(xdg-user-dir VIDEOS 2>/dev/null || true)"
    fi
    # xdg-user-dir prints HOME when the directory is not configured.
    [[ -n $dir && $dir != "$HOME" ]] || dir="$HOME/Videos"
    printf '%s' "$dir"
}

output_dir() {
    if [[ -n $OUTPUT ]]; then
        printf '%s' "${OUTPUT/#\~/$HOME}"
    else
        printf '%s/Recordings' "$(videos_dir)"
    fi
}

# List available monitors from hyprctl for mode=monitor.
# Parses the text output of "hyprctl monitors".
# Output: one line per monitor "name|description" (e.g. "HDMI-A-2|Philips ...").
list_monitors() {
    have hyprctl || return 1
    hyprctl monitors 2>/dev/null | awk '
        /^Monitor / {
            if (name != "") print name "|" desc
            # Extract monitor name: "Monitor HDMI-A-2 (ID 0):" -> "HDMI-A-2"
            sub(/^Monitor /, "")
            sub(/ .*$/, "")
            name = $0
            desc = ""
        }
        /^[[:space:]]+description:/ {
            sub(/^[[:space:]]+description:[[:space:]]*/, "")
            desc = $0
        }
        END { if (name != "") print name "|" desc }
    '
}

# Present monitors to the user via rofi. Returns the wf-recorder region
# string (x,y WxH) for the selected monitor. Self-contained — no dependency
# on pick_icon from the control center.
pick_monitor_ui() {
    local monitor_list="$1"
    local -a specs=()
    while IFS='|' read -r name desc; do
        specs+=($'\uf185|'"${desc:-$name}")
    done <<<"$monitor_list"

    local rows=()
    local spec
    for spec in "${specs[@]}"; do
        rows+=("${spec#*|}")
    done

    local idx
    idx="$(printf '%s\n' "${rows[@]}" | rofi -dmenu -i -p "Monitor" -no-fixed-num-lines -format i)" || return 1
    [[ $idx =~ ^[0-9]+$ ]] || return 1
    (( idx < ${#specs[@]} )) || return 1

    # Map index back to monitor name (first field before '|')
    local selected_name
    selected_name="$(sed -n "$((idx + 1))p" <<<"$monitor_list" | cut -d'|' -f1)"
    [[ -n $selected_name ]] || return 1

    # Get geometry from hyprctl text output for the selected monitor.
    # Format: "Monitor NAME (ID N):\n\tWxH@R at XxY"
    local geo
    geo="$(hyprctl monitors 2>/dev/null)"
    local in_monitor=0 x y w h
    while IFS= read -r line; do
        if [[ "$line" =~ ^Monitor[[:space:]]+${selected_name}[[:space:]] ]]; then
            in_monitor=1
            continue
        fi
        if (( in_monitor )); then
            local geo_re='^[[:space:]]+([0-9]+)x([0-9]+)@[^ ]+ at ([0-9]+)x([0-9]+)$'
            if [[ "$line" =~ $geo_re ]]; then
                w="${BASH_REMATCH[1]}"
                h="${BASH_REMATCH[2]}"
                x="${BASH_REMATCH[3]}"
                y="${BASH_REMATCH[4]}"
                printf '%s,%s %sx%s' "$x" "$y" "$w" "$h"
                return 0
            elif [[ "$line" =~ ^Monitor[[:space:]] ]]; then
                # Moved to next monitor without finding geometry
                break
            fi
        fi
    done <<<"$geo"
    die "cannot parse geometry for $selected_name (try region mode)"
}

audio_args() {
    local mode="$1" sink="" source=""
    case "$mode" in
        off|"") return 0 ;;
        system)
            have pactl && sink="$(pactl get-default-sink 2>/dev/null || true)"
            if [[ -n $sink ]]; then
                printf -- '-a%s.monitor\n' "$sink"
            else
                printf -- '-a\n'
            fi
            ;;
        mic)
            have pactl && source="$(pactl get-default-source 2>/dev/null || true)"
            if [[ -n $source ]]; then
                printf -- '-a%s\n' "$source"
            else
                printf -- '-a\n'
            fi
            ;;
        both)
            # wf-recorder accepts only one -a flag. Combine mic+system
            # into a virtual sink so both are captured.
            # Use module-null-sink (not module-combine-sink) to avoid
            # feedback: null-sink discards audio, so nothing plays back
            # through speakers. Then loopback both the system monitor and
            # mic into it, and record the combined monitor.
            have pactl || { printf -- '-a\n'; return 0; }
            source="$(pactl get-default-source 2>/dev/null || true)"
            sink="$(pactl get-default-sink 2>/dev/null || true)"
            if [[ -n $source && -n $sink ]]; then
                local combo lb_system lb_mic
                # Create a null sink (no hardware, no feedback)
                combo="$(pactl load-module module-null-sink \
                    sink_name=dotfiles-rec-combo \
                    sink_properties=device.description="Recording+Combo" \
                    2>/dev/null || true)"
                if [[ -n $combo ]]; then
                    # Route system audio (default sink monitor) → null sink
                    lb_system="$(pactl load-module module-loopback \
                        source="$sink.monitor" \
                        sink="dotfiles-rec-combo" \
                        2>/dev/null || true)"
                    # Route mic → null sink
                    lb_mic="$(pactl load-module module-loopback \
                        source="$source" \
                        sink="dotfiles-rec-combo" \
                        2>/dev/null || true)"
                    printf -- '-a%s.monitor\n' "dotfiles-rec-combo"
                    # Store all created module IDs for cleanup in stop().
                    # Loading loopbacks and not removing them is what caused
                    # the persistent microphone feedback after recording.
                    printf '%s\n%s\n%s\n' "$combo" "$lb_system" "$lb_mic" \
                        >"$COMBO_FILE"
                    return 0
                fi
            fi
            # Fallback: system audio only
            [[ -n $sink ]] && printf -- '-a%s.monitor\n' "$sink" || printf -- '-a\n'
            ;;
    esac
}

read_state() {
    pid=""
    file=""
    [[ -r $PID_FILE ]] || return 1
    { read -r pid; read -r file; } <"$PID_FILE"
    [[ $pid =~ ^[0-9]+$ ]]
}

running() {
    read_state || return 1
    kill -0 "$pid" 2>/dev/null
}

# Build the argument list for one attempt. $1 is the audio mode, $2 is the
# capture region (or empty for full-screen modes), $3 is the output file,
# $4 is the wf-recorder output name (empty for region/monitor modes).
recorder_args() {
    local audio_mode="$1" region="$2" file="$3" output="$4" device
    if [[ -n $region ]]; then
        printf -- '-g\n%s\n' "$region"
    fi
    if [[ -n $output ]]; then
        printf -- '-o\n%s\n' "$output"
    fi
    printf -- '-f\n%s\n' "$file"
    # libx264rgb encodes RGB directly, avoiding the grey/washed-out issue
    # caused by RGB→YUV range mismatch (TV 16-235 vs PC 0-255).
    # For VAAPI codecs (h264_vaapi, hevc_vaapi): use -p color_range=full
    # instead, e.g. wf-recorder -c h264_vaapi -d /dev/dri/renderD128 -p color_range=full
    printf -- '-c\nlibx264rgb\n-p\ncrf=23\n-r\n%s\n' "$FPS"
    printf -- '--no-damage\n'
    ((NO_DMABUF)) && printf -- '--no-dmabuf\n'
    while IFS= read -r device; do
        [[ -n $device ]] && printf '%s\n' "$device"
    done < <(audio_args "$audio_mode")
}

spawn() {
    local region="$1" file="$2" audio_mode="$3" output="${4:-}"
    local -a args=()
    mapfile -t args < <(recorder_args "$audio_mode" "$region" "$file" "$output")
    # Append, never truncate: start() clears the log once per recording, so
    # the both-audio fallback attempt keeps the first attempt's errors.
    printf 'wf-recorder %s\n' "${args[*]}" >>"$LOG_FILE"
    wf-recorder "${args[@]}" >>"$LOG_FILE" 2>&1 &
    pid=$!
}

start() {
    running && die "already recording ($file)"
    have wf-recorder || die "wf-recorder is not installed"

    load_config

    local region="" dir output=""
    case "$MODE" in
        region)
            have slurp || die "slurp is not installed"
            region="$(slurp)" || die "region selection cancelled"
            [[ -n $region ]] || die "region selection cancelled"
            ;;
        monitor)
            have hyprctl || die "hyprctl is not installed"
            local monitor_list monitor_choice
            monitor_list="$(list_monitors)" || die "cannot list monitors"
            [[ -n $monitor_list ]] || die "no monitors found"
            monitor_choice="$(pick_monitor_ui "$monitor_list")" || die "monitor selection cancelled"
            region="$monitor_choice"
            ;;
        window)
            # Record only the active window. Parse geometry from
            # hyprctl activewindow and pass as -g region to wf-recorder.
            have hyprctl || die "hyprctl is not installed"
            local win_info x y w h
            win_info="$(hyprctl activewindow 2>/dev/null || true)"
            [[ -n $win_info ]] || die "no active window"
            # hyprctl format: "\tat: X,Y" and "\tsize: W,H"
            local at_line size_line
            at_line="$(printf '%s\n' "$win_info" | grep -m1 '^[[:space:]]*at:')"
            size_line="$(printf '%s\n' "$win_info" | grep -m1 '^[[:space:]]*size:')"
            if [[ "$at_line" =~ at:[[:space:]]*([0-9]+),([0-9]+) ]]; then
                x="${BASH_REMATCH[1]}"
                y="${BASH_REMATCH[2]}"
            else
                die "cannot parse window position"
            fi
            if [[ "$size_line" =~ size:[[:space:]]*([0-9]+),([0-9]+) ]]; then
                w="${BASH_REMATCH[1]}"
                h="${BASH_REMATCH[2]}"
            else
                die "cannot parse window size"
            fi
            region="${x},${y} ${w}x${h}"
            ;;
        *)
            die "unknown capture mode: $MODE"
            ;;
    esac

    dir="$(output_dir)"
    mkdir -p "$dir" || die "cannot create $dir"
    file="$dir/rec-$(date +%Y%m%d-%H%M%S).mp4"

    # One fresh log per recording; spawn() appends to it.
    : >"$LOG_FILE" 2>/dev/null || true
    spawn "$region" "$file" "$AUDIO" "$output"
    sleep 0.4

    # Recording both sources fails on builds that accept a single --audio
    # device. Fall back to system audio instead of losing the whole take.
    if ! kill -0 "$pid" 2>/dev/null && [[ $AUDIO == both ]]; then
        spawn "$region" "$file" system "$output"
        sleep 0.4
    fi

    if ! kill -0 "$pid" 2>/dev/null; then
        rm -f -- "$PID_FILE"
        local detail=""
        [[ -r $LOG_FILE ]] && detail="$(tail -n 3 "$LOG_FILE" | tr '\n' ' ')"
        die "wf-recorder did not start${detail:+: $detail}"
    fi

    printf '%s\n%s\n' "$pid" "$file" >"$PID_FILE"
    notify "Recording started: $file"
    printf '%s\n' "$file"
}

stop() {
    running || { rm -f -- "$PID_FILE"; die "not recording"; }

    kill -INT "$pid" 2>/dev/null || true
    for _ in {1..50}; do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done

    # wf-recorder finalizes the mp4 before it exits, so a dead pid means the
    # file is complete. A survivor means the take is not saved: keep the
    # state files so a later stop can retry, and say so instead of lying.
    if kill -0 "$pid" 2>/dev/null; then
        die "recorder (pid $pid) did not stop in time; the file may be incomplete"
    fi

    # Clean up the combined audio sink and its loopback modules.
    if [[ -r $COMBO_FILE ]]; then
        local module_id
        while IFS= read -r module_id; do
            [[ -n $module_id ]] && pactl unload-module "$module_id" 2>/dev/null || true
        done <"$COMBO_FILE"
        rm -f -- "$COMBO_FILE"
    fi

    rm -f -- "$PID_FILE"
    notify "Recording saved: $file"
    printf '%s\n' "$file"
}

case "${1:-}" in
    start) start ;;
    stop) stop ;;
    toggle)
        if running; then
            stop
        else
            start
        fi
        ;;
    status)
        if running; then
            printf 'recording: %s\n' "$file"
        else
            printf 'recording: off\n'
        fi
        ;;
    -h|--help)
        printf 'Usage: %s start|stop|toggle|status\n' "$(basename "$0")"
        ;;
    *)
        printf 'Usage: %s start|stop|toggle|status\n' "$(basename "$0")" >&2
        exit 2
        ;;
esac
