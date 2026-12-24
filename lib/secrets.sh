# shellcheck shell=bash
# Secret scanner and forbidden-path checks shared by scripts/audit.sh,
# scripts/doctor.sh, scripts/sync.sh and hooks/pre-commit.
#
# Two scan modes walk the same SECRET_PATTERNS: scan_secrets over the
# working tree, scan_staged_secrets over the git index. Both exclude this
# file, scripts/audit.sh, hooks/pre-commit and the sudoers drop-ins (their
# syntax would match the patterns); secret_files lists the working-tree
# scan's additional exclusions.
[[ -n ${_DOTFILES_SECRETS:-} ]] && return 0
_DOTFILES_SECRETS=1

# Patterns that should never appear in a committed file.
SECRET_PATTERNS=(
    'sk-[A-Za-z0-9_-]{20,}'
    'gh[pousr]_[A-Za-z0-9]{20,}'
    'github_pat_[A-Za-z0-9_]{20,}'
    'glpat-[A-Za-z0-9_-]{20,}'
    'npm_[A-Za-z0-9]{30,}'
    'AKIA[0-9A-Z]{16}'
    'AIza[0-9A-Za-z_-]{35}'
    'xox[baprs]-[A-Za-z0-9-]{10,}'
    'AGE-SECRET-KEY-1[0-9A-Z]{50,}'
    '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
    'pwhash[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{4,}["'"'"']'
    'totp_secret[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{4,}["'"'"']'
    'cli_pw[[:space:]]*[:=][[:space:]]*true'
    '(api[_-]?key|access[_-]?token|client[_-]?secret|auth[_-]?token|password|passwd|secret)[[:space:]]*[:=][[:space:]]*["'"'"']?[^"'"'"'$@<%{ ][^"'"'"']{7,}'
)

secret_files() {
    local root="${1:-$DOTFILES_DIR}"

    # Excluded: scanner infrastructure (lib/secrets.sh defines the patterns,
    # scripts/audit.sh and hooks/pre-commit consume them; the exclusion keeps
    # future plumbing edits from tripping the scan), the two git-ignored
    # local trees — personal/ (private data) and .tasks/logs/ (run logs that
    # quote live-machine output) — and sudoers drop-ins, whose syntax carries
    # "NOPASSWD:" by definition and would otherwise match the passwd pattern.
    # Everything else is scanned, including shipped docs/, the tracked agent
    # docs, examples and test fixtures.
    find "$root" \
        -path "$root/.git" -prune -o \
        -path "$root/.superpowers" -prune -o \
        -path "$root/personal" -prune -o \
        -path "$root/.tasks/logs" -prune -o \
        -type f \
        ! -name 'LICENSE*' \
        ! -path "$root/lib/secrets.sh" \
        ! -path "$root/scripts/audit.sh" \
        ! -path "$root/hooks/pre-commit" \
        ! -path '*/sudoers/*' \
        ! -path '*/sudoers.d/*' \
        -print
}

# Prints "file:line:match" for every suspicious line.
scan_secrets() {
    local root="${1:-$DOTFILES_DIR}"
    local file pattern found=0

    while IFS= read -r file; do
        for pattern in "${SECRET_PATTERNS[@]}"; do
            # -H keeps the file name in the output: grep drops it for a
            # single-file search, leaving the fail list without a path.
            if grep -HnIiE -- "$pattern" "$file" 2>/dev/null; then
                found=1
            fi
        done
    done < <(secret_files "$root")

    return "$found"
}

# Scan a single candidate file, regardless of its extension. Used before a
# sync pull writes live content back into the repository.
scan_secret_content() {
    local file="$1"
    local pattern found=0

    [[ -r $file ]] || return 1

    for pattern in "${SECRET_PATTERNS[@]}"; do
        if grep -nIiE -- "$pattern" "$file" 2>/dev/null; then
            found=1
        fi
    done

    return "$found"
}

# Files that must be excluded from the repository entirely.
check_forbidden_paths() {
    local root="${1:-$DOTFILES_DIR}"
    local rel found=0

    for rel in \
        pihole.toml \
        .config/rclone/rclone.conf \
        .config/rustdesk \
        .config/opencode \
        personal/mimeapps.list; do
        if [[ -e $root/$rel ]]; then
            # An ignored file may live in the working tree without being part
            # of the repository; only tracked forbidden files are a failure.
            if command -v git >/dev/null 2>&1 \
                && git -C "$root" rev-parse --git-dir >/dev/null 2>&1 \
                && git -C "$root" check-ignore -q "$root/$rel"; then
                continue
            fi
            printf 'forbidden path present: %s\n' "$root/$rel"
            found=1
        fi
    done

    return "$found"
}

# Paths that must never enter the repository, regardless of .gitignore.
# The pre-commit hook uses this on staged paths; audit.sh uses it on the tree.
is_forbidden_path() {
    local path="${1#./}"
    local base="${path##*/}"

    case "$path" in
        personal/*|*/.config/opencode/*|*/.config/rustdesk/*)
            return 0
            ;;
    esac

    case "$base" in
        pihole.toml) return 0 ;;
        pihole.toml.*) [[ $base == pihole.toml.example ]] || return 0 ;;
        rclone.conf|id_rsa|id_ed25519) return 0 ;;
        .env|.env.*|*.key|*.pem|*.kdbx|*.ovpn|*.token|*.secret|*.pacnew|*.pacsave)
            return 0
            ;;
    esac

    return 1
}

# Output produced by matugen; templates are the source of truth.
is_generated_output_path() {
    local path="${1#./}"

    case "$path" in
        */matugen/templates/*) return 1 ;;
        modules/hypr/.config/hypr/colors.lua|\
        modules/waybar/.config/waybar/colors.css|\
        modules/rofi/.config/rofi/colors.rasi|\
        modules/kitty/.config/kitty/themes/Matugen.conf|\
        modules/theming/.config/gtk-3.0/colors.css|\
        modules/theming/.config/gtk-4.0/colors.css|\
        modules/dunst/.config/dunst/dunstrc|\
        modules/theming/.config/qt5ct/colors/*|\
        modules/theming/.config/qt6ct/colors/*|\
        modules/theming/.local/share/color-schemes/*|\
        modules/apps/.config/btop/themes/*|\
        modules/apps/.config/micro/colorschemes/*|\
        modules/apps/.config/spicetify/Themes/Sleek/color.ini|\
        modules/apps/.config/vesktop/themes/*)
            return 0
            ;;
    esac

    case "${path##*/}" in
        colors.lua|colors.css|colors.rasi|Matugen.conf) return 0 ;;
    esac

    return 1
}

# Scan only the staged (index) content. Prints "file:line:match" and returns
# nonzero when something matched, mirroring scan_secrets().
scan_staged_secrets() {
    local root="${1:-$DOTFILES_DIR}"
    local pattern out found=0

    for pattern in "${SECRET_PATTERNS[@]}"; do
        if out="$(git -C "$root" grep --cached -nIiE -e "$pattern" -- \
            . \
            ':(exclude)lib/secrets.sh' \
            ':(exclude)scripts/audit.sh' \
            ':(exclude)hooks/pre-commit' \
            ':(exclude)*/sudoers/*' \
            ':(exclude)*/sudoers.d/*' 2>/dev/null)"; then
            printf '%s\n' "$out"
            found=1
        fi
    done

    return "$found"
}
