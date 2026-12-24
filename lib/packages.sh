# shellcheck shell=bash
# Package catalog selection, per-application picker and installation.
#
# Source of truth is packages/catalog.tsv; the host and GPU columns gate
# every row, so a laptop-only or NVIDIA-only entry never appears on the
# wrong machine. Non-interactive runs select nothing and install nothing.
# spicetify-cli is installed by scripts/install-spicetify.sh, not by the
# package manager.
[[ -n ${_DOTFILES_PACKAGES:-} ]] && return 0
_DOTFILES_PACKAGES=1

SELECTED_CATEGORIES=()
SELECTED_APPLICATIONS=()
declare -gA PACKAGE_INSTALLED=()

CATALOG="$DOTFILES_DIR/packages/catalog.tsv"

# The order is the order of the category tabs in the installer.
CATEGORY_ORDER=(
    System Apps Hyprland Audio Network Development Games Virtualization
    Fonts Drivers Terminal Launcher Bar Notifications Browser Files Editor
    Music "System Monitor" Media
)

catalog_lines() {
    [[ -r $CATALOG ]] || return 0
    awk 'NF && $0 !~ /^#/' "$CATALOG"
}

catalog_categories() {
    local category
    for category in "${CATEGORY_ORDER[@]}"; do
        if catalog_lines | awk -F'\t' -v c="$category" '$2 == c { found = 1 } END { exit !found }'; then
            printf '%s\n' "$category"
        fi
    done
    catalog_lines | awk -F'\t' '{ print $2 }' | sort -u | while IFS= read -r category; do
        case " ${CATEGORY_ORDER[*]} " in
            *" $category "*) ;;
            *) printf '%s\n' "$category" ;;
        esac
    done
}

catalog_category_count() {
    catalog_lines | awk -F'\t' -v c="$1" '$2 == c { n++ } END { print n + 0 }'
}

catalog_category_defaults() {
    catalog_lines | awk -F'\t' -v c="$1" '$2 == c && $4 == "yes" { n++ } END { print n + 0 }'
}

# No comma: gum reads --selected as a comma-separated list, and a comma here
# used to drop the whole preselection.
category_label() {
    printf '%s — %s packages (%s default)' \
        "$1" "$(catalog_category_count "$1")" "$(catalog_category_defaults "$1")"
}

# Prints package<TAB>category<TAB>role<TAB>default<TAB>host<TAB>gpu<TAB>description<TAB>aur.
catalog_rows_for_category() {
    catalog_lines | awk -F'\t' -v c="$1" '$2 == c'
}

catalog_current_host() {
    printf '%s' "${HOST_NAME:-}"
}

catalog_current_gpu() {
    printf '%s' "${GPU_PROFILE:-}"
}

# The host column gates the picker: a host-specific row (laptop) is offered
# only on that host type, host=any rows stay visible everywhere. GPU-specific
# packages are filtered the same way, so an NVIDIA driver is never offered on
# AMD.
catalog_applicable() {
    local row_host="$1" row_gpu="$2" gpu

    [[ $row_host == any || $row_host == "$(catalog_current_host)" ]] || return 1

    gpu="$(catalog_current_gpu)"
    [[ $row_gpu == any || -z $gpu ]] && return 0
    [[ ",$row_gpu," == *",$gpu,"* ]]
}

# Prints the default packages for the current host and GPU.
catalog_default_packages() {
    local pkg _category _role default host gpu _description _aur
    while IFS=$'\t' read -r pkg _category _role default host gpu _description _aur; do
        [[ $default == yes ]] || continue
        catalog_applicable "$host" "$gpu" || continue
        printf '%s\n' "$pkg"
    done < <(catalog_lines)
}

package_manager() {
    if command -v pacman >/dev/null 2>&1; then
        printf 'pacman\n'
    elif command -v apt-get >/dev/null 2>&1; then
        printf 'apt\n'
    elif command -v dnf >/dev/null 2>&1; then
        printf 'dnf\n'
    else
        printf 'unknown\n'
    fi
}

package_installed_map() {
    ((${#PACKAGE_INSTALLED[@]})) && return 0
    command -v pacman >/dev/null 2>&1 || return 0
    local pkg
    while IFS= read -r pkg; do
        [[ -n $pkg ]] && PACKAGE_INSTALLED["$pkg"]=1
    done < <(pacman -Qq 2>/dev/null || true)
    # Spicetify is not a pacman package. Keep the function's status at 0:
    # a missing optional command must not abort the installer under set -e.
    if command -v spicetify >/dev/null 2>&1; then
        PACKAGE_INSTALLED[spicetify-cli]=1
    fi
    return 0
}

app_installed() {
    package_installed_map
    [[ -n ${PACKAGE_INSTALLED[$1]:-} ]] && printf '1' || printf '0'
}

app_label() {
    local role="$1" pkg="$2" installed="$3" description="${4:-}" aur="${5:-no}"
    local label symbol text

    case "$role" in
        main)
            symbol="$(tui_symbol star)"
            text="main, config in repo"
            ;;
        alt)
            symbol="$(tui_symbol circle)"
            text="alternative, package only"
            ;;
        *)
            symbol="$(tui_symbol dot)"
            text="package"
            ;;
    esac

    label="$symbol $pkg — $text"
    [[ $aur == yes ]] && label+=" (AUR)"
    if [[ -n $description ]]; then
        description="${description//,/;}"
        label+=" — ${description:0:80}"
    fi
    [[ $installed == 1 ]] && label+=" $(tui_symbol check)"

    # Keep the label plain. gum (and its version) decides whether ANSI in the
    # input is preserved or stripped; a decorated label would then stop
    # matching the line it returns, and the selection would be discarded.
    printf '%s' "$label"
}

select_categories() {
    local -a categories=() labels=()
    local category

    SELECTED_CATEGORIES=()
    mapfile -t categories < <(catalog_categories)

    ((${#categories[@]} == 0)) && return 0

    # Non-interactive mode: install no packages.
    if (( ASSUME_YES )) || [[ ! -t 0 ]]; then
        return 0
    fi

    local label
    for category in "${categories[@]}"; do
        labels+=("$(category_label "$category")")
    done
    # Every category starts selected; individual packages keep their default.
    # shellcheck disable=SC2034 # read by tui_checklist
    TUI_CHECKED_ITEMS=("${labels[@]}")

    tui_checklist "Package categories" "${labels[@]}"
    local line
    for line in "${TUI_SELECTION[@]}"; do
        SELECTED_CATEGORIES+=("${line%% — *}")
    done
}

select_apps() {
    SELECTED_APPLICATIONS=()

    if (( ASSUME_YES )) || [[ ! -t 0 ]]; then
        # Non-interactive mode: nothing was selected, so nothing installs.
        return 0
    fi

    local category pkg role default host gpu description aur
    local -a packages=() labels=() checked=()
    local index

    tui_legend
    for category in "${SELECTED_CATEGORIES[@]}"; do
        packages=()
        labels=()
        checked=()

        while IFS=$'\t' read -r pkg _category role default host gpu description aur; do
            catalog_applicable "$host" "$gpu" || continue
            packages+=("$pkg")
            labels+=("$(app_label "$role" "$pkg" "$(app_installed "$pkg")" "$description" "$aur")")
            [[ $default == yes ]] && checked+=("${labels[-1]}")
        done < <(catalog_rows_for_category "$category")

        ((${#labels[@]})) || continue

        # shellcheck disable=SC2034 # read by tui_checklist_indexes
        TUI_CHECKED_ITEMS=("${checked[@]}")
        tui_checklist_indexes "$category" "${labels[@]}"
        for index in "${TUI_SELECTION_INDEXES[@]}"; do
            SELECTED_APPLICATIONS+=("${packages[$index]}")
        done
    done

    if ((${#SELECTED_APPLICATIONS[@]} == 0)) && ((${#labels[@]})); then
        warn "the $(tui_backend) picker returned no choices"
        info "run ./scripts/diagnose-picker.sh here and report the last lines"
    fi
}

collect_packages() {
    printf '%s\n' "${SELECTED_APPLICATIONS[@]:-}" | sed '/^$/d' | sort -u
}

install_packages() {
    local -a all=() missing=()
    local pkg
    mapfile -t all < <(collect_packages)

    if ((${#all[@]} == 0)); then
        info "no packages selected"
        return 0
    fi

    package_installed_map
    for pkg in "${all[@]}"; do
        [[ -n ${PACKAGE_INSTALLED[$pkg]:-} ]] || missing+=("$pkg")
    done

    if ((${#missing[@]} == 0)); then
        ok "all selected packages are already installed"
        return 0
    fi

    info "${#missing[@]} package(s) to install:"
    printf '  %s\n' "${missing[@]}"

    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} would install the packages listed above"
        return 0
    fi

    if ! tui_confirm "Install these packages now?" yes; then
        warn "package installation skipped"
        return 0
    fi

    # Spicetify is installed by its upstream script, not by pacman or an AUR
    # helper. Keep it in the catalog so it sits with the other Music apps.
    local -a script_packages=() manager_packages=()
    for pkg in "${missing[@]}"; do
        case "$pkg" in
            spicetify-cli) script_packages+=("$pkg") ;;
            *)             manager_packages+=("$pkg") ;;
        esac
    done
    if ((${#script_packages[@]})); then
        run bash "$DOTFILES_DIR/scripts/install-spicetify.sh" --yes
    fi
    missing=("${manager_packages[@]}")
    ((${#missing[@]})) || return 0

    local manager
    manager="$(package_manager)"
    if [[ $manager == pacman ]] && (( EUID != 0 )) \
        && ! command -v sudo >/dev/null 2>&1; then
        die "sudo is required to install packages"
    fi

    case "$manager" in
        pacman)
            local -a official=() aur=()
            declare -A OFFICIAL=()
            while IFS= read -r pkg; do OFFICIAL["$pkg"]=1; done < <(pacman -Slq 2>/dev/null || true)
            for pkg in "${missing[@]}"; do
                if [[ -n ${OFFICIAL[$pkg]:-} ]]; then
                    official+=("$pkg")
                else
                    aur+=("$pkg")
                fi
            done
            if ((${#official[@]})); then
                run sudo pacman -S --needed "${official[@]}" \
                    || warn "pacman did not finish (conflict or declined); continuing"
            fi
            if ((${#aur[@]})); then
                local helper=""
                if command -v yay >/dev/null 2>&1; then
                    helper="yay"
                elif command -v paru >/dev/null 2>&1; then
                    helper="paru"
                fi
                if [[ -n $helper ]]; then
                    if [[ $helper == yay ]]; then
                        run "$helper" "${AUR_GPG_FLAGS[@]}" -S --needed "${aur[@]}" \
                            || warn "AUR helper did not finish; continuing"
                    else
                        run "$helper" -S --needed "${aur[@]}" \
                            || warn "AUR helper did not finish; continuing"
                    fi
                else
                    warn "no AUR helper found (yay/paru); install manually:"
                    printf '  %s\n' "${aur[@]}"
                fi
            fi
            ;;
        apt)
            run sudo apt-get install -y "${missing[@]}" \
                || warn "apt did not finish; continuing"
            ;;
        dnf)
            run sudo dnf install -y "${missing[@]}" \
                || warn "dnf did not finish; continuing"
            ;;
        *)
            warn "unknown package manager; install manually:"
            printf '  %s\n' "${missing[@]}"
            return 1
            ;;
    esac

    if [[ $manager == pacman ]]; then
        unset PACKAGE_INSTALLED
        declare -gA PACKAGE_INSTALLED=()
        package_installed_map
        local -a not_installed=()
        for pkg in "${manager_packages[@]}"; do
            [[ -n ${PACKAGE_INSTALLED[$pkg]:-} ]] || not_installed+=("$pkg")
        done
        if ((${#not_installed[@]})); then
            warn "not installed: ${not_installed[*]} (conflict or declined); continuing"
            return 0
        fi
        ok "installed ${#manager_packages[@]} package(s)"
    fi
}
