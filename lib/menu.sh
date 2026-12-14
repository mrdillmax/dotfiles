# shellcheck shell=bash
# Interactive main menu. Every entry calls the lib/ action or the module script
# directly, in the installer process, so there is no flag map to keep in sync.
[[ -n ${_DOTFILES_MENU:-} ]] && return 0
_DOTFILES_MENU=1

MENU_HOST="${MENU_HOST:-}"
MENU_GPU="${MENU_GPU:-}"

menu_prerequisite_hint() {
    local -a missing=()
    local tool
    for tool in gum jq git; do
        command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
    done
    ((${#missing[@]})) || return 0
    warn "missing tools: ${missing[*]}"
    info "on a fresh system run ./bootstrap.sh first; the menu falls back to plain bash"
}

# Empty output means the action is available; otherwise the reason is printed.
menu_unavailable_reason() {
    case "$1" in
        lid|lid-*)
            [[ ${MENU_HOST:-${HOST_NAME:-}} == laptop ]] || printf 'laptop host only'
            ;;
        system-grub)
            case "${MENU_GPU:-${GPU_PROFILE:-}}" in
                nvidia|hybrid) ;;
                *) printf 'NVIDIA or hybrid GPU only' ;;
            esac
            ;;
        system-*)
            if (( !DRY_RUN )) && (( EUID != 0 )) && ! command -v sudo >/dev/null 2>&1; then
                printf 'sudo not found'
            fi
            ;;
    esac
}

menu_title_for() {
    case "$1" in
        main)        printf 'Main menu' ;;
        install)     printf 'Installation' ;;
        settings)    printf 'Settings' ;;
        system)      printf 'System (/etc, sudo required)' ;;
        kernel)      printf 'Kernel' ;;
        maintenance) printf 'Maintenance' ;;
        theme)       printf 'Wallpaper and theme' ;;
        idle)        printf 'Idle and lock' ;;
        lid)         printf 'Lid switch' ;;
        gamemode)    printf 'Game mode' ;;
        restore)     printf 'Restore a backup' ;;
        sync)        printf 'Sync live changes' ;;
        binds)       printf 'Keybind cheatsheet' ;;
        profiles)    printf 'Monitor profiles' ;;
        *)           printf '%s' "$1" ;;
    esac
}

menu_items_for() {
    case "$1" in
        main)
            printf '%s\n' \
                'setup|First-time setup (recommended)|packages -> configuration -> system -> kernel' \
                'profile|Profile|host and GPU profile' \
                'apps|1. Packages|choose categories and applications' \
                'modules|2. Configuration files|link dotfiles and enable user services' \
                'menu:system|3. System configuration|/etc files, sudo required' \
                'menu:kernel|4. Kernel|CPU-level aware kernel selection' \
                'menu:maintenance|Maintenance|doctor, DNS check, restore, uninstall, sync, hooks'
            printf '%s|%s|%s\n' dryrun \
                "Dry run: $([[ ${DRY_RUN:-0} == 1 ]] && printf 'on' || printf 'off')" \
                'toggle for every action'
            printf '%s\n' 'exit|Exit|leave without doing anything'
            ;;
        settings)
            printf '%s\n' \
                'monitors|Monitors|detect and write the monitor layout' \
                'mouse|Mouse and touchpad|interactive sensitivity tuner' \
                'cursor|Cursor|theme and size' \
                'menu:theme|Wallpaper and theme|set wallpaper, regenerate colours' \
                'autostart|Autostart|manage applications started at login' \
                'menu:idle|Idle and lock|laptop power profiles' \
                'menu:lid|Lid switch|actions when the lid closes or opens' \
                'menu:gamemode|Game mode|on, off, toggle or status' \
                'menu:profiles|Monitor profiles|apply, watch or status' \
                'menu:binds|Keybind cheatsheet|plain table, rofi menu or JSON'
            ;;
        system)
            printf '%s\n' \
                'system-all|Everything|apply every /etc file (backups kept)' \
                'system-dns|DNS (Pi-hole and Unbound)|resolver chain and NetworkManager' \
                'system-zram|zram|compressed swap in RAM' \
                'system-cpupower|cpupower|CPU governor' \
                'system-services|System services|units and the pacman hook' \
                'system-pacman|pacman and makepkg|parallel downloads, MAKEFLAGS' \
                'system-grub|GRUB and mkinitcpio|NVIDIA boot flags and theme'
            ;;
        kernel)
            printf '%s\n' \
                'kernel-report|Show CPU level|read-only report' \
                'kernel-install|Install a kernel|offer kernels at or below the CPU level'
            ;;
        maintenance)
            printf '%s\n' \
                'doctor|Doctor|read-only health check' \
                'dns-check|DNS check|resolv.conf -> Pi-hole -> unbound' \
                'menu:restore|Restore|list backups and restore one' \
                'remove-modules|Remove modules|choose modules to uninstall, optionally with packages' \
                'uninstall|Uninstall all|remove every installed file and restore originals' \
                'menu:sync|Sync|status, diff, pull or packages' \
                'hooks|Git hooks|install the repository pre-commit hook'
            ;;
        theme)
            printf '%s\n' \
                'wallpaper|Set wallpaper|store a path and apply it' \
                'theme-generate|Regenerate colours|matugen from the current wallpaper' \
                'theme-menu|Theme menu|wallpaper, mode and scheme in one menu'
            ;;
        idle)
            printf '%s\n' \
                'idle-status|Status|show the active profile' \
                'idle-apply|Apply|apply the current profile now' \
                'idle-configure|Configure|prompt for every timeout' \
                'idle-watch|Watch|re-apply when AC or battery changes'
            ;;
        lid)
            printf '%s\n' \
                'lid-status|Status|show the current behaviour' \
                'lid-closed|Lid closed|apply the closed action' \
                'lid-open|Lid open|apply the open action'
            ;;
        gamemode)
            printf '%s\n' \
                'gamemode-status|Status|show the current mode' \
                'gamemode-on|On|enable game mode' \
                'gamemode-off|Off|disable game mode' \
                'gamemode-toggle|Toggle|switch the current mode'
            ;;
        restore)
            printf '%s\n' \
                'restore-list|List backups|show backups and file counts' \
                'restore-date|Restore one|enter the backup date'
            ;;
        sync)
            printf '%s\n' \
                'sync-status|Status|files that differ from the repository' \
                'sync-diff|Diff|unified diffs for those files' \
                'sync-pull|Pull|copy live changes back after confirmation' \
                'sync-packages|Packages|compare installed packages with packages/catalog.tsv'
            ;;
        binds)
            printf '%s\n' \
                'binds-plain|Plain table|aligned cheatsheet in the terminal' \
                'binds-rofi|Rofi menu|searchable keybind menu' \
                'binds-json|JSON|machine-readable output'
            ;;
        profiles)
            printf '%s\n' \
                'profiles-status|Status|configured layout and detected monitors' \
                'profiles-apply|Apply|apply the configured layout once' \
                'profiles-watch|Watch|apply on hotplug events'
            ;;
    esac
}

menu_summary() {
    local monitors cpu
    monitors="$(detect_monitors 2>/dev/null | wc -l)"
    cpu="$(detect_cpu_level)"
    tui_header 'dotfiles'
    printf 'host: %s   gpu: %s   monitors: %s   CPU: x86-64-%s   dry run: %s\n\n' \
        "${MENU_HOST:-${HOST_NAME:-unknown}}" \
        "${MENU_GPU:-${GPU_PROFILE:-unknown}}" \
        "$monitors" \
        "$cpu" \
        "$([[ ${DRY_RUN:-0} == 1 ]] && printf 'on' || printf 'off')"
}

menu_decorate() {
    local entry="$1" id label description reason
    IFS='|' read -r id label description <<<"$entry"
    reason="$(menu_unavailable_reason "$id")"
    if [[ -n $reason ]]; then
        printf '%s|%s %s|unavailable: %s\n' "$id" "$(tui_symbol unavailable)" "$label" "$reason"
    else
        printf '%s|%s|%s\n' "$id" "$label" "$description"
    fi
}

menu_join() {
    local IFS=,
    printf '%s' "$*"
}

# Run a module or helper script in-process; --dry-run is the only flag the
# installer still owns, so forward it instead of re-running install.sh.
menu_run_script() {
    local -a args=("$@")
    (( DRY_RUN )) && args+=(--dry-run)
    bash "${args[@]}"
}

menu_action_modules() {
    install_config_files
    finish_install
}

menu_action_apps() {
    # shellcheck disable=SC2034 # read by select_categories/select_apps
    SELECTED_CATEGORIES=()
    # shellcheck disable=SC2034 # read by collect_packages
    SELECTED_APPLICATIONS=()
    select_categories
    select_apps
    install_packages
    finish_install
}

menu_action_cursor() {
    # The cursor module pulls in uwsm and theming; install it like any other
    # configuration change, then restore the empty default selection.
    local saved_arg="${MODULES_ARG:-}"
    MODULES_ARG=cursor
    install_config_files
    finish_install
    MODULES_ARG="$saved_arg"
}

menu_action_profile() {
    local host gpu
    host="$(tui_radio 'Host profile' desktop laptop)" || return 0
    gpu="$(tui_radio 'GPU profile' nvidia amd intel hybrid vm software)" || return 0
    MENU_HOST="$host"
    MENU_GPU="$gpu"
    HOST_NAME="$host"
    GPU_PROFILE="$gpu"
    # Re-read the new host's appearance and cursor settings: the actions below
    # run in this process instead of in a fresh install.sh child.
    if declare -F load_host_settings >/dev/null; then
        load_host_settings
    fi
    if declare -F load_cursor_conf >/dev/null; then
        load_cursor_conf
    fi
    info "profile: $host / $gpu"
}

menu_action_wallpaper() {
    local current='' path
    [[ -r $REAL_HOME/.config/hypr/wallpaper.path ]] && current="$(<"$REAL_HOME/.config/hypr/wallpaper.path")"
    path="$(tui_input 'Wallpaper path' "$current")" || return 0
    [[ -n $path ]] || return 0
    set_wallpaper "$path"
}

menu_action_restore_date() {
    local date
    date="$(tui_input 'Backup date (YYYY-MM-DD_HHMMSS)' '')" || return 0
    [[ -n $date ]] || return 0
    restore_run "$date" || warn "restore finished with status $?"
}

# /etc files need root. The system stage is re-run under sudo in a fresh
# installer process; everything else stays in this one.
menu_system_action() {
    local -a components=("$@")
    if (( DRY_RUN || EUID == 0 )); then
        system_configs_stage "${components[@]}"
    else
        run_stage_as_root system_configs_stage "${components[@]}"
    fi
}

# Choose installed modules and uninstall just those, with an optional package
# removal. Full uninstall stays a separate entry.
menu_action_remove_modules() {
    local state="${XDG_STATE_HOME:-${REAL_HOME:-$HOME}/.local/state}/dotfiles/managed.tsv"
    local source mod line rc=0
    local -a modules=() selected=()
    local remove_packages=0

    if [[ -r $state ]]; then
        while IFS=$'\t' read -r _ _ source _; do
            [[ $source == "$DOTFILES_DIR/modules/"* ]] || continue
            mod="${source#"$DOTFILES_DIR"/modules/}"
            mod="${mod%%/*}"
            [[ " ${modules[*]} " == *" $mod "* ]] && continue
            modules+=("$mod")
        done <"$state"
    fi
    # Fileless modules (hyprtools) never appear in managed.tsv; list every
    # repository module so packages can still be removed.
    for mod_dir in "$DOTFILES_DIR"/modules/*/; do
        mod="$(basename "$mod_dir")"
        [[ -r $mod_dir/module.conf ]] || continue
        [[ " ${modules[*]} " == *" $mod "* ]] && continue
        modules+=("$mod")
    done
    mapfile -t modules < <(printf '%s\n' "${modules[@]}" | sort)

    if ((${#modules[@]} == 0)); then
        warn "no installed modules were recorded"
        return 0
    fi

    # shellcheck disable=SC2034 # read by tui_checklist
    TUI_CHECKED_ITEMS=()
    tui_checklist "Modules to uninstall" "${modules[@]}"
    for line in "${TUI_SELECTION[@]}"; do
        selected+=("$line")
    done
    ((${#selected[@]})) || { info "no modules selected"; return 0; }

    if ! tui_confirm "Uninstall ${#selected[@]} module(s)?" no; then
        info "module removal cancelled"
        return 0
    fi
    if tui_confirm "Also remove their packages?" no; then
        remove_packages=1
    fi

    REMOVE_PACKAGES="$remove_packages"
    uninstall_run "$(menu_join "${selected[@]}")" || rc=$?
    # shellcheck disable=SC2034 # read by uninstall_run
    REMOVE_PACKAGES=0
    ((rc == 0)) || warn "action finished with status $rc"
}

menu_action() {
    local rc=0
    case "$1" in
        setup)            run_setup ;;
        profile)          menu_action_profile ;;
        modules)          menu_action_modules ;;
        apps)             menu_action_apps ;;
        all)              install_config_files; install_packages_stage; finish_install ;;
        spicetify)        menu_run_script "$DOTFILES_DIR/scripts/install-spicetify.sh" ;;
        monitors)         configure_monitors; configure_dock_layout ;;
        mouse)            bash "$DOTFILES_DIR/modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh" --repo "$DOTFILES_DIR" ;;
        cursor)           menu_action_cursor ;;
        wallpaper)        menu_action_wallpaper ;;
        theme-generate)   generate_theme ;;
        theme-menu)       menu_run_script "$DOTFILES_DIR/modules/theme-menu/home/.local/bin/theme-menu.sh" ;;
        autostart)        menu_run_script "$DOTFILES_DIR/modules/autostart/home/.local/bin/autostart.sh" pick ;;
        idle-status)      menu_run_script "$DOTFILES_DIR/modules/idle/home/.local/bin/idle-tune.sh" status ;;
        idle-apply)       menu_run_script "$DOTFILES_DIR/modules/idle/home/.local/bin/idle-tune.sh" apply ;;
        idle-configure)   menu_run_script "$DOTFILES_DIR/modules/idle/home/.local/bin/idle-tune.sh" configure ;;
        idle-watch)       menu_run_script "$DOTFILES_DIR/modules/idle/home/.local/bin/idle-tune.sh" watch ;;
        lid-status)       menu_run_script "$DOTFILES_DIR/modules/lid/home/.local/bin/lid-handler.sh" status ;;
        lid-closed)       menu_run_script "$DOTFILES_DIR/modules/lid/home/.local/bin/lid-handler.sh" closed ;;
        lid-open)         menu_run_script "$DOTFILES_DIR/modules/lid/home/.local/bin/lid-handler.sh" open ;;
        gamemode-status)  menu_run_script "$DOTFILES_DIR/modules/gamemode/home/.local/bin/gamemode.sh" status ;;
        gamemode-on)      menu_run_script "$DOTFILES_DIR/modules/gamemode/home/.local/bin/gamemode.sh" on ;;
        gamemode-off)     menu_run_script "$DOTFILES_DIR/modules/gamemode/home/.local/bin/gamemode.sh" off ;;
        gamemode-toggle)  menu_run_script "$DOTFILES_DIR/modules/gamemode/home/.local/bin/gamemode.sh" toggle ;;
        system-all)       menu_system_action ;;
        system-dns)       menu_system_action dns ;;
        system-zram)      menu_system_action zram ;;
        system-cpupower)  menu_system_action cpupower ;;
        system-services)  menu_system_action services ;;
        system-pacman)    menu_system_action pacman ;;
        system-grub)      menu_system_action grub ;;
        kernel-report)    kernel_report; printf '\n' ;;
        kernel-install)   install_kernel ;;
        doctor)           bash "$DOTFILES_DIR/scripts/doctor.sh" ;;
        dns-check)        bash "$DOTFILES_DIR/scripts/dns-check.sh" ;;
        restore-list)     restore_run || warn "restore finished with status $?" ;;
        restore-date)     menu_action_restore_date ;;
        remove-modules)   menu_action_remove_modules ;;
        uninstall)        uninstall_run || rc=$? ;;
        sync-status)      menu_run_script "$DOTFILES_DIR/scripts/sync.sh" status ;;
        sync-diff)        menu_run_script "$DOTFILES_DIR/scripts/sync.sh" diff ;;
        sync-pull)        menu_run_script "$DOTFILES_DIR/scripts/sync.sh" pull ;;
        sync-packages)    menu_run_script "$DOTFILES_DIR/scripts/sync.sh" packages ;;
        binds-plain)      bash "$DOTFILES_DIR/modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh" ;;
        binds-rofi)       bash "$DOTFILES_DIR/modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh" --rofi ;;
        binds-json)       bash "$DOTFILES_DIR/modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh" --json ;;
        profiles-status)  menu_run_script "$DOTFILES_DIR/modules/monitor-profiles/home/.local/bin/monitor-profiles.sh" status ;;
        profiles-apply)   menu_run_script "$DOTFILES_DIR/modules/monitor-profiles/home/.local/bin/monitor-profiles.sh" apply ;;
        profiles-watch)   menu_run_script "$DOTFILES_DIR/modules/monitor-profiles/home/.local/bin/monitor-profiles.sh" watch ;;
        hooks)            menu_run_script "$DOTFILES_DIR/scripts/install-hooks.sh" ;;
        *)                warn "no action for menu item: $1" ;;
    esac
    ((rc == 0)) || warn "action finished with status $rc"
}

menu_loop() {
    local name="$1" title choice reason entry
    local -a entries=()
    title="$(menu_title_for "$name")"

    while true; do
        entries=()
        if [[ $name == main ]]; then
            menu_summary
        fi
        while IFS= read -r entry; do
            [[ -n $entry ]] && entries+=("$(menu_decorate "$entry")")
        done < <(menu_items_for "$name"; [[ $name != main ]] && printf 'back|Back|return to the previous menu\n')

        tui_menu "$title" "${entries[@]}" || return 0
        choice="$TUI_CHOICE"

        case "$choice" in
            back|exit) return 0 ;;
            dryrun)
                DRY_RUN=$((!DRY_RUN))
                info "dry run: $([[ $DRY_RUN == 1 ]] && printf 'on' || printf 'off')"
                ;;
            menu:*) menu_loop "${choice#menu:}" ;;
            *)
                reason="$(menu_unavailable_reason "$choice")"
                if [[ -n $reason ]]; then
                    warn "unavailable: $reason"
                    continue
                fi
                # Keep the menu alive when an action fails: in-process calls
                # must not end the installer through errexit.
                menu_action "$choice" || warn "action finished with status $?"
                ;;
        esac
    done
}

menu_main() {
    MENU_HOST="${MENU_HOST:-$HOST_NAME}"
    MENU_GPU="${MENU_GPU:-$GPU_PROFILE}"
    menu_prerequisite_hint
    menu_loop main
}

menu_menu_names() {
    printf '%s\n' main settings system kernel maintenance theme idle lid gamemode restore sync binds profiles
}
