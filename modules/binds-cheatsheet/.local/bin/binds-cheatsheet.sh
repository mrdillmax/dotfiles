#!/usr/bin/env bash
# Hyprland keybind cheatsheet generated from the Lua configuration.
#
# Hyprland 0.57 with Lua dispatchers reports opaque numeric arguments in
# `hyprctl binds -j`, so the readable source is the Lua configuration:
#   ~/.config/hypr/hyprland.lua and its bind section files (binds.lua,
#   workspaces.lua).
#
# Output: plain table (default), markdown, JSON, or a rofi menu.
# Management: --add, --delete, --duplicates, --broken, --free-keys.
set -uo pipefail

REAL_HOME="${HOME:?HOME is not set}"
CONFIG="${HYPRLAND_CONFIG:-$REAL_HOME/.config/hypr/hyprland.lua}"
# --file replaces CONFIG below; the default path stays the --file var fallback.
main_config="$CONFIG"
FILE_ARG=""

MODE="plain"
CHECK_DUPLICATES=0
CHECK_BROKEN=0
ADD_KEY=""
ADD_COMMAND=""
DEL_KEY=""

usage() {
    cat <<'EOF'
Usage: binds-cheatsheet.sh [options]

  --plain         aligned table (default)
  --markdown      markdown table
  --json          JSON array of {keybind, action, dynamic, broken}
  --rofi          show the table in rofi (falls back to plain)
  --rofi-edit     pick a bind and print "<config>:<line>" for an editor
  --rofi-delete   pick a bind in rofi, confirm, then delete it
  --add KEY CMD   append a bind using "SUPER + KEY" (e.g. "SHIFT + X")
  --delete KEY    remove the bind whose keybind matches KEY (as in --plain)
  --duplicates    print duplicate keybinds and exit 1 when any exist
  --broken        list exec binds whose command is missing, exit 1 when any
  --free-keys     list unbound SUPER / SUPER + SHIFT key combinations
  --file PATH     parse another Hyprland Lua config (unresolved vars
                  fall back to the main config's values)
  -h, --help      this help
EOF
}

die() { printf 'binds-cheatsheet: %s\n' "$*" >&2; exit 1; }
ok() { printf 'ok %s\n' "$*" >&2; }

while (($#)); do
    case "$1" in
        --plain)      MODE="plain" ;;
        --markdown)   MODE="markdown" ;;
        --json)       MODE="json" ;;
        --rofi)       MODE="rofi" ;;
        --rofi-edit)  MODE="rofi-edit" ;;
        --rofi-delete) MODE="rofi-delete" ;;
        --add)        MODE="add"; ADD_KEY="${2:?missing key for --add}"; ADD_COMMAND="${3:?missing command for --add}"; shift 2 ;;
        --delete)     MODE="delete"; DEL_KEY="${2:?missing keybind for --delete}"; shift 2 ;;
        --duplicates) CHECK_DUPLICATES=1 ;;
        --broken)     CHECK_BROKEN=1 ;;
        --free-keys)  MODE="free" ;;
        --file)       CONFIG="${2:?missing value for --file}"; FILE_ARG="$CONFIG"; shift ;;
        -h|--help)    usage; exit 0 ;;
        *)            die "unknown option: $1 (see --help)" ;;
    esac
    shift
done

[[ -r $CONFIG ]] || die "cannot read config: $CONFIG"

trim() {
    local value="$1"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    printf '%s' "$value"
}

# Collapse the spacing around "+" and runs of spaces, so --add/--delete match
# the table form however the user typed the combo.
normalize_combo() {
    printf '%s' "$1" | sed 's/[[:space:]]*+[[:space:]]*/ + /g; s/[[:space:]][[:space:]]*/ /g'
}

json_escape() {
    local value="$1"
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    value="${value//$'\n'/\\n}"
    value="${value//$'\t'/\\t}"
    printf '%s' "$value"
}

# Variables from the [VAR] section, e.g. local terminal = "kitty". Section
# files (binds.lua, workspaces.lua) take their values from the main config's
# context table, so a --file scan on one of them resolves the names from the
# default main config too.
declare -A VARS=()

parse_vars() {
    local file="$1" line
    while IFS= read -r line; do
        if [[ $line =~ ^local[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=[[:space:]]*\"(.*)\"[[:space:]]*$ ]]; then
            VARS["${BASH_REMATCH[1]}"]="${BASH_REMATCH[2]}"
        elif [[ $line =~ ^local[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=[[:space:]]*os\.getenv\(\"HOME\"\)[[:space:]]*\.\.[[:space:]]*\"(.*)\"[[:space:]]*$ ]]; then
            VARS["${BASH_REMATCH[1]}"]="$REAL_HOME${BASH_REMATCH[2]}"
        fi
    done <"$file"
}

if [[ -n $FILE_ARG ]]; then
    # Parse the default main config first so the --file target's own
    # definitions win; skip it when the target is that very file.
    if [[ $main_config != "$FILE_ARG" ]] && [[ -r $main_config ]]; then
        parse_vars "$main_config"
    fi
fi
parse_vars "$CONFIG"

# Split at the first top-level comma, ignoring commas inside quotes/brackets.
split_bind_args() {
    local text="$1"
    local i ch depth=0 quote="" left="" right=""

    for ((i = 0; i < ${#text}; i++)); do
        ch="${text:i:1}"
        if [[ -n $quote ]]; then
            [[ $ch == "$quote" ]] && quote=""
            left+="$ch"
            continue
        fi
        case "$ch" in
            '"'|"'") quote="$ch"; left+="$ch" ;;
            '('|'['|'{') depth=$((depth + 1)); left+="$ch" ;;
            ')'|']'|'}') depth=$((depth - 1)); left+="$ch" ;;
            ,) if ((depth == 0)); then right="${text:i+1}"; break; else left+="$ch"; fi ;;
            *) left+="$ch" ;;
        esac
    done

    printf '%s\t%s\n' "$(trim "$left")" "$(trim "$right")"
}

resolve_expr() {
    local expr
    expr="$(trim "$1")"

    if [[ $expr =~ ^\"(.*)\"$ ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $expr =~ ^\'(.*)\'$ ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ -n ${VARS[$expr]:-} ]]; then
        printf '%s' "${VARS[$expr]}"
        return 0
    fi
    printf '%s' "$expr"
}

normalize_key() {
    local expr="$1"
    local dynamic=0 key stripped

    stripped="${expr//mainMod/}"
    stripped="$(printf '%s' "$stripped" | sed 's/"[^"]*"//g; s/'"'"'[^'"'"']*'"'"'//g')"
    if [[ $stripped =~ [A-Za-z_] ]]; then
        dynamic=1
    fi

    key="${expr//mainMod/SUPER}"
    key="${key//\"/}"
    key="${key//\'/}"
    key="${key//../}"
    key="$(printf '%s' "$key" | tr -s ' ')"
    key="$(trim "$key")"
    key="$(printf '%s' "$key" | sed 's/[[:space:]]*+[[:space:]]*/ + /g')"
    if ((dynamic)); then
        key="$(printf '%s' "$key" | sed 's/[^[:space:]]*$/<dynamic>/')"
    fi

    printf '%s\t%s\n' "$key" "$dynamic"
}

# Content of the first balanced (...) call after a prefix, e.g. exec_cmd(...).
extract_call_arg() {
    local text="$1" prefix="$2"
    local rest="${text#*"$prefix"}"
    local i ch depth=0 quote="" inner=""

    [[ $rest == "("* ]] || return 1
    for ((i = 1; i < ${#rest}; i++)); do
        ch="${rest:i:1}"
        if [[ -n $quote ]]; then
            [[ $ch == "$quote" ]] && quote=""
            inner+="$ch"
            continue
        fi
        case "$ch" in
            '"'|"'") quote="$ch"; inner+="$ch" ;;
            '(') depth=$((depth + 1)); inner+="$ch" ;;
            ')') if ((depth == 0)); then break; else depth=$((depth - 1)); inner+="$ch"; fi ;;
            *) inner+="$ch" ;;
        esac
    done

    printf '%s' "$inner"
}

normalize_action() {
    local action
    action="$(trim "$1")"

    if [[ $action == *'hl.dsp.exec_cmd('* ]]; then
        printf 'exec: %s' "$(resolve_expr "$(extract_call_arg "$action" 'hl.dsp.exec_cmd')")"
        return 0
    fi
    if [[ $action == *'window.close()'* ]]; then
        printf 'close window'
        return 0
    fi
    if [[ $action == *'window.float'* ]]; then
        printf 'toggle floating'
        return 0
    fi
    if [[ $action == *'window.fullscreen'* ]]; then
        printf 'toggle fullscreen'
        return 0
    fi
    if [[ $action =~ hl\.dsp\.focus\(\{[^}]*workspace[[:space:]]*=[[:space:]]*\"?([^\"}]+)\"? ]]; then
        printf 'focus workspace %s' "$(trim "${BASH_REMATCH[1]}")"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.window\.move\(\{[^}]*workspace[[:space:]]*=[[:space:]]*\"?([^\"}]+)\"? ]]; then
        printf 'move window to workspace %s' "$(trim "${BASH_REMATCH[1]}")"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.window\.move\(\{[^}]*direction[[:space:]]*=[[:space:]]*\"([a-z]+)\" ]]; then
        printf 'move window %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.focus\(\{[^}]*direction[[:space:]]*=[[:space:]]*\"([a-z]+)\" ]]; then
        printf 'focus %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.workspace\.toggle_special\(\"([^\"]+)\" ]]; then
        printf 'toggle special workspace %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.layout\(\"([^\"]+)\" ]]; then
        printf 'layout %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action == *'window.drag()'* ]]; then
        printf 'drag window'
        return 0
    fi
    if [[ $action == *'window.resize('* ]]; then
        printf 'resize window'
        return 0
    fi
    if [[ $action == *'zoom(-'* ]]; then
        printf 'cursor zoom out'
        return 0
    fi
    if [[ $action == *'zoom('* ]]; then
        if [[ $action == *'zoom()'* ]]; then
            printf 'cursor zoom'
        else
            printf 'cursor zoom in'
        fi
        return 0
    fi
    if [[ $action == 'function('* ]]; then
        printf 'dynamic workspace bind'
        return 0
    fi

    printf '%s' "$action"
}

KEYS=()
ACTIONS=()
DYNAMIC=()
LINES=()
SOURCES=()

collect_binds() {
    local file="$1" line line_number=0 key_expr action_expr key dynamic action rest

    while IFS= read -r line; do
        ((line_number++))
        [[ $line == *'hl.bind('* ]] || continue

        rest="${line#*hl.bind(}"
        IFS=$'\t' read -r key_expr action_expr < <(split_bind_args "$rest")
        [[ -n $key_expr ]] || continue

        IFS=$'\t' read -r key dynamic < <(normalize_key "$key_expr")
        action="$(normalize_action "$action_expr")"

        KEYS+=("$key")
        ACTIONS+=("$action")
        DYNAMIC+=("$dynamic")
        LINES+=("$line_number")
        SOURCES+=("$file")
    done <"$file"
}

# The repo's bind section files live next to the main config and carry the
# binds. The first section file that exists and carries binds owns them:
# --add writes into it instead of the main config. A section file is
# a "return function" chunk, so a file without binds must not become the
# target: appending after its end would not compile.
BIND_SECTIONS=(binds workspaces)

# Scan order in default mode: section files first (the main binds), then the
# main config (orchestration, no binds of its own), then the optional module
# files, which ship their own bind files next to the main config. --file
# narrows the scan and the write target to one.
BIND_FILE="$CONFIG"
scan_files=()
if [[ -n $FILE_ARG ]]; then
    scan_files=("$CONFIG")
else
    for section in "${BIND_SECTIONS[@]}"; do
        section_file="${CONFIG%/*}/$section.lua"
        [[ -r $section_file ]] || continue
        scan_files+=("$section_file")
        if [[ $BIND_FILE == "$CONFIG" ]] && grep -q 'hl\.bind(' "$section_file"; then
            BIND_FILE="$section_file"
        fi
    done
    scan_files+=("$CONFIG")
    for extra in osd recorder emoji nightlight lid; do
        extra_file="${CONFIG%/*}/$extra.lua"
        [[ -r $extra_file ]] && scan_files+=("$extra_file")
    done
fi

for scan_file in "${scan_files[@]}"; do
    collect_binds "$scan_file"
done

if ((${#KEYS[@]} == 0)); then
    die "no hl.bind() lines found"
fi

# --------------------------------------------------------------- broken ------

declare -a BROKEN=()
declare -a BROKEN_WORD=()

# Prints the word that cannot run and returns 0, or returns 1 when the
# command is fine. Heuristic: the first word that is neither a VAR=value
# environment prefix nor an option is the command; a word with / is a path.
bind_missing_word() {
    local -a words
    read -ra words <<<"$1"
    local word path
    for word in "${words[@]}"; do
        [[ $word == *=* || $word == -* ]] && continue
        path="${word/#\~/$REAL_HOME}"
        if [[ $path == */* ]]; then
            [[ -x $path ]] && return 1
            printf '%s' "$word"
            return 0
        fi
        command -v "$word" >/dev/null 2>&1 && return 1
        printf '%s' "$word"
        return 0
    done
    return 1
}

compute_broken() {
    local i missing
    for i in "${!KEYS[@]}"; do
        BROKEN[i]=0
        BROKEN_WORD[i]=""
        [[ ${ACTIONS[$i]} == 'exec: '* ]] || continue
        if missing="$(bind_missing_word "${ACTIONS[$i]#exec: }")"; then
            BROKEN[i]=1
            BROKEN_WORD[i]="$missing"
        fi
    done
}

compute_broken

# The line --add inserts after: the last hl.bind line, moved past the
# loop's closing end when that bind sits inside a for/while/repeat block
# (a bind there would run once per loop iteration). Block nesting comes
# from a Lua keyword stack — openers do/if/function/repeat, closers
# end/until — with "--" comments and quoted strings stripped so only code
# counts. The scan is line-based: a block comment spanning several lines
# or a string containing "--" would skew the count.
add_anchor_line() {
    local file="$1" last_bind="$2" line n=0 kw hits
    local -a stack=()
    local loops=0

    while IFS= read -r line || [[ -n $line ]]; do
        ((n += 1))
        hits="$(sed "s/\"[^\"]*\"//g; s/'[^']*'//g" <<<"${line%%--*}" |
            grep -oE '\b(do|if|function|repeat|end|until)\b')"
        while read -r kw; do
            case "$kw" in
                do|repeat)   stack+=(loop); loops=$((loops + 1)) ;;
                if|function) stack+=(block) ;;
                end|until)
                    if ((${#stack[@]})); then
                        [[ ${stack[${#stack[@]} - 1]} == loop ]] && loops=$((loops - 1))
                        unset 'stack[${#stack[@]} - 1]'
                    fi
                    ;;
            esac
        done <<<"$hits"
        if ((n == last_bind)); then
            if ((loops == 0)); then
                printf '%s\n' "$last_bind"
                return 0
            fi
        elif ((n > last_bind)) && ((loops == 0)); then
            printf '%s\n' "$n"
            return 0
        fi
    done <"$file"
    printf '%s\n' "$n"
}

add_bind() {
    local suffix command candidate escaped line_no i

    suffix="$(trim "$1")"
    command="$(trim "$2")"
    [[ -n $suffix ]] || die "missing key after SUPER"
    [[ $suffix =~ ^[A-Za-z0-9_+.[:space:]-]+$ ]] || die "invalid key: $suffix (use letters, digits, +, ., _ or -)"
    [[ -n $command && $command != *$'\n'* ]] || die "the command must be a single non-empty line"

    candidate="SUPER + $suffix"
    candidate="$(normalize_combo "$candidate")"
    for i in "${!KEYS[@]}"; do
        if [[ ${KEYS[$i]} == "$candidate" ]]; then
            die "keybind already exists: $candidate -> ${ACTIONS[$i]}"
        fi
    done

    escaped="${command//\\/\\\\}"
    escaped="${escaped//\"/\\\"}"

    # Insert after the last existing bind so the new line stays in the binds
    # section instead of landing below the window rules at the end of the
    # file; a bind generated inside a loop must not gain a sibling in the
    # loop body (add_anchor_line moves the anchor past the loop). Match the
    # anchor's indentation: section files keep their binds inside the
    # returned function.
    local last_bind last_indent tmp anchor
    last_bind="$(grep -n 'hl\.bind(' "$BIND_FILE" | tail -n1)"
    last_bind="${last_bind%%:*}"
    tmp="$(mktemp)"

    if [[ -n $last_bind ]]; then
        anchor="$(add_anchor_line "$BIND_FILE" "$last_bind")"
        last_indent="$(sed -n "${anchor}p" "$BIND_FILE")"
        last_indent="${last_indent%%[![:space:]]*}"
        {
            head -n "$anchor" "$BIND_FILE"
            printf -- '%s-- Added by binds-cheatsheet on %s\n' "$last_indent" "$(date +%F)"
            printf '%shl.bind(mainMod .. " + %s", hl.dsp.exec_cmd("%s"))\n\n' "$last_indent" "$suffix" "$escaped"
            tail -n "+$((anchor + 1))" "$BIND_FILE"
        } >"$tmp"
        line_no=$((anchor + 2))
    else
        {
            cat "$BIND_FILE"
            [[ -s $BIND_FILE && -n "$(tail -c1 "$BIND_FILE")" ]] && printf '\n'
            printf -- '-- Added by binds-cheatsheet on %s\n' "$(date +%F)"
            printf 'hl.bind(mainMod .. " + %s", hl.dsp.exec_cmd("%s"))\n' "$suffix" "$escaped"
        } >"$tmp"
        line_no="$(wc -l <"$tmp")"
    fi

    # Write through the destination so a stow-linked file (the install links
    # the repo files into $HOME) stays a symlink instead of being replaced.
    cat -- "$tmp" >"$BIND_FILE"
    rm -f -- "$tmp"

    ok "added $candidate"
    printf '%s:%s\n' "$BIND_FILE" "$line_no"
}

add_bind_prompt() {
    local suffix command
    local theme="${XDG_CONFIG_HOME:-$HOME/.config}/rofi/launcher.rasi"

    if command -v rofi >/dev/null 2>&1 && [[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]]; then
        suffix="$(printf '\n' | rofi -theme "$theme" -dmenu -p "" -l 0 \
            -no-fixed-num-lines \
            -theme-str 'entry { placeholder: "Key after SUPER (e.g. SHIFT + X)"; }')" || return 1
        command="$(printf '\n' | rofi -theme "$theme" -dmenu -p "" -l 0 \
            -no-fixed-num-lines \
            -theme-str 'entry { placeholder: "Command"; }')" || return 1
    elif [[ -t 0 ]]; then
        printf 'Key after SUPER (e.g. SHIFT + X): '
        read -r suffix || return 1
        printf 'Command: '
        read -r command || return 1
    else
        return 1
    fi
    add_bind "$suffix" "$command"
}

if [[ $MODE == add ]]; then
    add_bind "$ADD_KEY" "$ADD_COMMAND"
    exit $?
fi

# ---------------------------------------------------------------- delete -----

delete_bind() {
    local want="$1" i matches=0 matched=-1
    local source line del_from tmp

    want="$(trim "$want")"
    want="$(normalize_combo "$want")"
    [[ -n $want ]] || die "missing keybind for --delete"

    for i in "${!KEYS[@]}"; do
        [[ ${KEYS[$i]} == "$want" ]] || continue
        if ((DYNAMIC[i])); then
            die "refusing to delete dynamic bind: $want"
        fi
        matches=$((matches + 1))
        matched=$i
    done
    ((matches > 0)) || die "no keybind matches: $want (see --plain)"
    ((matches == 1)) || die "ambiguous: $matches binds match $want; resolve with --duplicates first"

    source="${SOURCES[$matched]}"
    line="${LINES[$matched]}"
    # Drop the "-- Added by binds-cheatsheet" comment together with the bind
    # when the bind was added by this script. The comment carries the bind's
    # indentation, so match it past leading whitespace.
    del_from="$line"
    if ((line > 1)) && grep -q '^[[:space:]]*-- Added by binds-cheatsheet' <<< "$(sed -n "$((line - 1))p" "$source")"; then
        del_from=$((line - 1))
    fi

    tmp="$(mktemp)"
    sed "${del_from},${line}d" "$source" >"$tmp"
    cat -- "$tmp" >"$source"
    rm -f -- "$tmp"

    ok "deleted $want from $source (was line $line)"
}

if [[ $MODE == delete ]]; then
    delete_bind "$DEL_KEY"
    exit $?
fi

# ------------------------------------------------------------- duplicates ----

find_duplicates() {
    local i found=0
    local -A seen=()

    for i in "${!KEYS[@]}"; do
        ((DYNAMIC[i])) && continue
        if [[ -n ${seen[${KEYS[$i]}]:-} ]]; then
            printf '%s\n' "${KEYS[$i]}"
            found=1
        fi
        seen["${KEYS[$i]}"]=1
    done

    return "$found"
}

if ((CHECK_DUPLICATES)); then
    duplicates="$(find_duplicates)"
    if [[ -z $duplicates ]]; then
        printf 'No duplicate keybinds.\n'
        exit 0
    fi
    printf 'Duplicate keybinds:\n'
    printf '  %s\n' "$duplicates" | sort -u
    exit 1
fi

# ---------------------------------------------------------------- broken -----

if ((CHECK_BROKEN)); then
    broken_found=0
    for i in "${!KEYS[@]}"; do
        ((BROKEN[i])) || continue
        printf '  %s  -> %s not found (%s:%s)\n' \
            "${KEYS[$i]}" "${BROKEN_WORD[$i]}" \
            "${SOURCES[$i]##*/}" "${LINES[$i]}"
        broken_found=1
    done
    if ((broken_found)); then
        exit 1
    fi
    printf 'No broken keybinds.\n'
    exit 0
fi

# ------------------------------------------------------------------- free ----

print_free() {
    local i key combo c full skip printed u
    local -a used=()
    local -a candidates=()

    for ((c = 1; c <= 12; c++)); do candidates+=("F$c"); done
    for c in {a..z}; do candidates+=("$c"); done

    # Suffixes of all SUPER binds, e.g. "X" or "SHIFT + X".
    for i in "${!KEYS[@]}"; do
        key="${KEYS[$i]}"
        [[ $key == "SUPER + "* ]] || continue
        used+=("${key#SUPER + }")
    done

    for combo in "SUPER +" "SUPER + SHIFT +"; do
        printed=0
        for c in "${candidates[@]}"; do
            full="$combo $c"
            suffix="${full#SUPER + }"
            skip=0
            for u in "${used[@]}"; do
                [[ ${u,,} == "${suffix,,}" ]] && skip=1 && break
            done
            ((skip)) && continue
            ((printed)) || { printf '%s:\n' "$combo"; printed=1; }
            printf '  %s\n' "$full"
        done
    done
}

# ------------------------------------------------------------------ output ---

print_plain() {
    local i width=4 marker
    for i in "${!KEYS[@]}"; do
        ((${#KEYS[$i]} > width)) && width=${#KEYS[$i]}
    done

    printf '%-*s  %s\n' "$width" "KEYBIND" "ACTION"
    for i in "${!KEYS[@]}"; do
        marker="$([[ ${BROKEN[$i]} == 1 ]] && printf ' ⚠' || printf '')"
        printf '%-*s  %s%s\n' "$width" "${KEYS[$i]}" "${ACTIONS[$i]}" "$marker"
    done
}

print_markdown() {
    local i action marker
    printf '| Keybind | Action |\n'
    printf '|---------|--------|\n'
    for i in "${!KEYS[@]}"; do
        action="${ACTIONS[$i]//|/\\|}"
        marker="$([[ ${BROKEN[$i]} == 1 ]] && printf ' ⚠' || printf '')"
        # shellcheck disable=SC2016
        printf '| `%s` | %s%s |\n' "${KEYS[$i]}" "$action" "$marker"
    done
}

print_json() {
    local i
    printf '['
    for i in "${!KEYS[@]}"; do
        ((i)) && printf ','
        printf '{"keybind":"%s","action":"%s","dynamic":%s,"broken":%s}' \
            "$(json_escape "${KEYS[$i]}")" \
            "$(json_escape "${ACTIONS[$i]}")" \
            "$([[ ${DYNAMIC[$i]} == 1 ]] && echo true || echo false)" \
            "$([[ ${BROKEN[$i]} == 1 ]] && echo true || echo false)"
    done
    printf ']\n'
}

rofi_icon_for_key() {
    [[ "${1:-}" == SUPER* ]] && printf '' || printf ''
}

print_rofi() {
    local i icon marker
    local -a rows=()

    for i in "${!KEYS[@]}"; do
        icon="$(rofi_icon_for_key "${KEYS[$i]}")"
        marker="$([[ ${BROKEN[$i]} == 1 ]] && printf ' ⚠' || printf '')"
        rows+=("<span font='JetBrainsMono Nerd Font 13'>${icon}</span>  ${KEYS[$i]}  ${ACTIONS[$i]}${marker}")
    done

    if command -v rofi >/dev/null 2>&1 && [[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]]; then
        printf '%s\n' "${rows[@]}" | rofi -theme "${XDG_CONFIG_HOME:-$HOME/.config}/rofi/launcher.rasi" -dmenu -p "" -no-custom -no-fixed-num-lines -markup-rows \
            -theme-str 'entry { placeholder: "Hyprland binds"; }'
    else
        print_plain
    fi
}

print_rofi_edit() {
    local i icon index bind_index
    local -a rows=("<span font='JetBrainsMono Nerd Font 13'></span>  Add keybind")

    for i in "${!KEYS[@]}"; do
        icon="$(rofi_icon_for_key "${KEYS[$i]}")"
        rows+=("<span font='JetBrainsMono Nerd Font 13'>${icon}</span>  $(printf '%-28s %s' "${KEYS[$i]}" "${ACTIONS[$i]}")")
    done

    if ! command -v rofi >/dev/null 2>&1 || [[ -z ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]]; then
        return 1
    fi
    index="$(printf '%s\n' "${rows[@]}" | rofi \
        -theme "${XDG_CONFIG_HOME:-$HOME/.config}/rofi/launcher.rasi" \
        -dmenu -p "" -no-fixed-num-lines -markup-rows -format i \
        -theme-str 'window { width: 820px; } entry { placeholder: "Keybinds — pick one to edit"; }')" || return 1
    [[ $index =~ ^[0-9]+$ ]] || return 1
    if ((index == 0)); then
        add_bind_prompt || return 1
        return 0
    fi
    bind_index=$((index - 1))
    ((bind_index < ${#KEYS[@]})) || return 1
    printf '%s:%s\n' "${SOURCES[$bind_index]}" "${LINES[$bind_index]}"
}

print_rofi_delete() {
    local i icon index bind_index choice
    local theme="${XDG_CONFIG_HOME:-$HOME/.config}/rofi/launcher.rasi"
    local -a rows=() idx=()

    # Dynamic binds cannot be deleted (delete_bind refuses them), so they
    # stay out of the picker instead of failing after the confirmation.
    for i in "${!KEYS[@]}"; do
        if ((DYNAMIC[i])); then
            continue
        fi
        icon="$(rofi_icon_for_key "${KEYS[$i]}")"
        idx+=("$i")
        rows+=("<span font='JetBrainsMono Nerd Font 13'>${icon}</span>  $(printf '%-28s %s' "${KEYS[$i]}" "${ACTIONS[$i]}")")
    done
    if ((${#rows[@]} == 0)); then
        die "no deletable keybinds"
    fi

    if ! command -v rofi >/dev/null 2>&1 || [[ -z ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]]; then
        return 1
    fi
    index="$(printf '%s\n' "${rows[@]}" | rofi \
        -theme "$theme" \
        -dmenu -p "" -no-custom -no-fixed-num-lines -markup-rows -format i \
        -theme-str 'window { width: 820px; } entry { placeholder: "Keybinds — pick one to delete"; }')" || return 1
    [[ $index =~ ^[0-9]+$ ]] || return 1
    ((index < ${#rows[@]})) || return 1
    bind_index="${idx[$index]}"

    choice="$(printf 'Yes\nNo\n' | rofi \
        -theme "$theme" \
        -dmenu -p "" -no-custom \
        -theme-str "entry { placeholder: \"Delete ${KEYS[$bind_index]}?\"; }")" || return 1
    [[ $choice == Yes ]] || return 1

    delete_bind "${KEYS[$bind_index]}"
}

case "$MODE" in
    plain)     print_plain ;;
    markdown)  print_markdown ;;
    json)      print_json ;;
    rofi)      print_rofi ;;
    rofi-edit) print_rofi_edit ;;
    rofi-delete) print_rofi_delete ;;
    free)      print_free ;;
esac
