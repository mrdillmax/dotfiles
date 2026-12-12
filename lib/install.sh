# shellcheck shell=bash
# Core install logic: module file linking, template rendering, the module and
# package stages, and the first-run setup orchestrator. install.sh sources this
# after the other lib files; the functions read the setup globals it sets
# (REAL_HOME, STATE_DIR, BACKUP_DIR, HOST_NAME, GPU_PROFILE, MODULES, ...).
[[ -n ${_DOTFILES_INSTALL_LIB:-} ]] && return 0
_DOTFILES_INSTALL_LIB=1

obsidian_vault() {
    local candidate
    for candidate in "$REAL_HOME"/Obsidian/*/; do
        if [[ -d $candidate ]]; then
            basename "$candidate"
            return 0
        fi
    done
    printf 'Obsidian\n'
}

install_module_files() {
    local name="$1"
    local root="$DOTFILES_DIR/modules/$name/home"
    local src rel dst firefox_profile

    # Plugin variant: no home/ files; link the plugin directory instead.
    if [[ $name == split-monitor-workspaces ]]; then
        local plugin_src="$DOTFILES_DIR/modules/$name/plugin"
        if [[ -d $plugin_src ]]; then
            local plugin_dst="$REAL_HOME/.config/hypr/plugins/split-monitor-workspaces"
            # A leftover empty directory would make ln create the link inside it.
            (( DRY_RUN )) || rmdir "$plugin_dst" 2>/dev/null || true
            link_path "$plugin_src" "$plugin_dst"
        else
            warn "split-monitor-workspaces: plugin directory not found"
        fi
        return 0
    fi

    [[ -d $root ]] || return 0

    while IFS= read -r src; do
        rel="${src#"$root"/}"
        local templated=0
        if [[ $rel == *@FIREFOX_PROFILE_DIR@* ]]; then
            if ! firefox_profile="$(firefox_profile_dir)"; then
                if [[ -z ${_FIREFOX_WARNED:-} ]]; then
                    warn "Firefox profile not found; skipping its chrome files (start Firefox once, then re-run)"
                    _FIREFOX_WARNED=1
                fi
                continue
            fi
            rel="${rel//@FIREFOX_PROFILE_DIR@/$firefox_profile}"
        fi
        if [[ $rel == *@OBSIDIAN_VAULT@* ]]; then
            templated=1
        fi
        rel="${rel//@OBSIDIAN_VAULT@/$(obsidian_vault)}"
        if [[ $rel == *.in ]]; then
            dst="$REAL_HOME/${rel%.in}"
            render_template "$src" "$dst"
        elif (( templated )); then
            dst="$REAL_HOME/$rel"
            copy_file "$src" "$dst" 0644
        else
            dst="$REAL_HOME/$rel"
            link_path "$src" "$dst"
        fi
    done < <(find "$root" -type f | sort)

    load_module_conf "$DOTFILES_DIR/modules/$name/module.conf"
    local entry link target
    for entry in "${SYMLINKS[@]:-}"; do
        [[ -n $entry ]] || continue
        link="${entry%%:*}"
        target="${entry#*:}"
        if [[ -e $target ]]; then
            link_path "$target" "$REAL_HOME/$link"
        else
            warn "skipping symlink $REAL_HOME/$link: target missing ($target)"
        fi
    done
}

terminal_service_for() {
    case "$1" in
        kitty)     printf 'kitty.desktop' ;;
        foot)      printf 'foot.desktop' ;;
        ghostty)   printf 'com.mitchellh.ghostty.desktop' ;;
        alacritty) printf 'Alacritty.desktop' ;;
        wezterm)   printf 'org.wezfurlong.wezterm.desktop' ;;
        *)         printf '' ;;
    esac
}

selected_terminal() {
    local name
    if [[ " ${MODULES[*]} " == *" kitty "* || -n $(command -v kitty 2>/dev/null) ]]; then
        printf 'kitty'
        return 0
    fi
    for name in foot ghostty alacritty wezterm; do
        if command -v "$name" >/dev/null 2>&1; then
            printf '%s' "$name"
            return 0
        fi
    done
    return 1
}

render_template() {
    local src="$1" dst="$2"
    local content tmp profile
    content="$(<"$src")"

    if [[ $content == *@FIREFOX_PROFILE_DIR@* ]]; then
        if profile="$(firefox_profile_dir)"; then
            content="${content//@FIREFOX_PROFILE_DIR@/$profile}"
        else
            warn "Firefox profile not found; writing $dst without the Firefox theme entry"
            content="$(printf '%s\n' "$content" | awk '
                /^\[templates\.firefox\]/ { skip = 1; next }
                skip && /^\[/              { skip = 0 }
                !skip                      { print }
            ')"
        fi
    fi

    content="${content//@HOME@/$REAL_HOME}"
    content="${content//@OBSIDIAN_VAULT@/$(obsidian_vault)}"
    content="${content//@CURSOR_THEME@/$CURSOR_THEME}"
    content="${content//@CURSOR_SIZE@/$CURSOR_SIZE}"
    content="${content//@CONTROL_CENTER_BIND@/$CONTROL_CENTER_BIND}"
    content="${content//@UI_FONT@/$UI_FONT}"
    content="${content//@UI_SIZE@/$UI_SIZE}"
    content="${content//@MONO_FONT@/$MONO_FONT}"
    content="${content//@MONO_SIZE@/$MONO_SIZE}"
    content="${content//@ICON_THEME@/$ICON_THEME}"
    content="${content//@GTK_THEME@/$GTK_THEME}"
    content="${content//@QT_UI_FONT5@/$QT_UI_FONT5}"
    content="${content//@QT_MONO_FONT5@/$QT_MONO_FONT5}"
    content="${content//@QT_UI_FONT6@/$QT_UI_FONT6}"
    content="${content//@QT_MONO_FONT6@/$QT_MONO_FONT6}"
    content="${content//@TERMINAL_APP@/$TERMINAL_APP}"
    content="${content//@TERMINAL_SERVICE@/$TERMINAL_SERVICE}"

    tmp="$(mktemp)"
    printf '%s\n' "$content" >"$tmp"
    copy_file "$tmp" "$dst" 0644 "$src"
    rm -f -- "$tmp"
}

render_uwsm() {
    local profile_env="$DOTFILES_DIR/profiles/gpu/$GPU_PROFILE/env"
    local module="$DOTFILES_DIR/modules/uwsm"
    local tmp

    [[ -r $profile_env ]] || die "missing GPU profile: $profile_env"

    tmp="$(mktemp)"
    {
        printf '# Generated by install.sh: uwsm env for GPU profile %s.\n' "$GPU_PROFILE"
        printf '# Source of truth: modules/uwsm/env.common + profiles/gpu/%s/env\n\n' "$GPU_PROFILE"
        cat -- "$module/env.common"
        printf '\n'
        cat -- "$profile_env"
        printf '\n# === Cursor ===\n'
        printf 'export XCURSOR_THEME="%s"\n' "$CURSOR_THEME"
        printf 'export XCURSOR_SIZE=%s\n' "$CURSOR_SIZE"
    } >"$tmp"
    copy_file "$tmp" "$REAL_HOME/.config/uwsm/env" 0644 "$module/env.common"

    local host_hypr="$DOTFILES_DIR/hosts/$HOST_NAME/env-hyprland"
    {
        printf '# Generated by install.sh: Hyprland-only environment.\n\n'
        cat -- "$module/env-hyprland.common"
        if [[ -r $host_hypr ]]; then
            printf '\n'
            cat -- "$host_hypr"
        fi
        if [[ -r $REAL_HOME/.config/uwsm/env-hyprland.local ]]; then
            printf '\n'
            cat -- "$REAL_HOME/.config/uwsm/env-hyprland.local"
        fi
    } >"$tmp"
    copy_file "$tmp" "$REAL_HOME/.config/uwsm/env-hyprland" 0644 "$module/env-hyprland.common"
    rm -f -- "$tmp"
}

# Waybar reads the first config it finds (config, then config.jsonc). Remove
# the names we no longer manage so an old copy cannot shadow the new layout.
cleanup_legacy_waybar_config() {
    local dir="$REAL_HOME/.config/waybar" legacy

    [[ -d $dir ]] || return 0
    for legacy in config config.json; do
        [[ -e $dir/$legacy || -L $dir/$legacy ]] || continue
        LAST_BACKUP=""
        backup_path "$dir/$legacy"
        run rm -f -- "$dir/$legacy"
        warn "removed legacy Waybar $legacy (backup: ${LAST_BACKUP:-none})"
    done
}

# The workspace variants are mutually exclusive. When the plugin is not part
# of the selection, remove its symlink so a stale plugin cannot load at
# runtime. Only symlinks are touched; a real directory belongs to the user.
cleanup_split_monitor_plugin() {
    local dst="$REAL_HOME/.config/hypr/plugins/split-monitor-workspaces"

    [[ -L $dst ]] || return 0
    LAST_BACKUP=""
    backup_path "$dst"
    run rm -f -- "$dst"
    warn "removed split-monitor-workspaces plugin symlink (backup: ${LAST_BACKUP:-none})"
}

# Units of deselected modules are stale: the module's scripts are not
# installed, so the unit can never start (battery-alert on a desktop is the
# known case). Remove the ones the installer linked; report a byte-identical
# plain copy instead of deleting it — a non-symlink may belong to the user.
cleanup_deselected_module_units() {
    # A narrowed run (MODULES_ARG, e.g. the cursor menu action) says nothing
    # about the rest of the system: only a full install knows the complete
    # intended set, so only a full install prunes.
    [[ -z ${MODULES_ARG:-} ]] || return 0

    local dir="$REAL_HOME/.config/systemd/user"
    local unit unit_name target rel mod mod_dir candidate daemon_reload=0

    [[ -d $dir ]] || return 0

    while IFS= read -r unit; do
        rel=""
        unit_name="$(basename "$unit")"
        if [[ -L $unit ]]; then
            target="$(readlink -f -- "$unit" 2>/dev/null || true)"
            case "$target" in
                "$DOTFILES_DIR"/modules/*) rel="${target#"$DOTFILES_DIR"/modules/}" ;;
            esac
        else
            # A plain file is only stale when it is a byte-identical copy of a
            # repo unit; a user-modified unit is never touched.
            for mod_dir in "$DOTFILES_DIR"/modules/*/; do
                candidate="${mod_dir}home/.config/systemd/user/$unit_name"
                [[ -f $candidate ]] && cmp -s -- "$candidate" "$unit" && {
                    rel="${candidate#"$DOTFILES_DIR"/modules/}"
                    break
                }
            done
        fi
        [[ -n $rel ]] || continue

        mod="${rel%%/*}"
        [[ " ${MODULES[*]} " == *" $mod "* ]] && continue

        if [[ -L $unit ]]; then
            LAST_BACKUP=""
            backup_path "$unit"
            (( DRY_RUN )) || systemctl --user disable --now "$unit_name" >/dev/null 2>&1 || true
            run rm -f -- "$unit"
            warn "removed stale unit of deselected module $mod: $unit (backup: ${LAST_BACKUP:-none})"
            daemon_reload=1
        else
            warn "stale copy of the deselected module $mod unit; remove it manually: rm -- $unit"
        fi
    done < <(find "$dir" -maxdepth 1 \( -type f -o -type l \) \
        \( -name '*.service' -o -name '*.timer' \) 2>/dev/null | sort)

    if (( daemon_reload )) && ! (( DRY_RUN )); then
        systemctl --user daemon-reload >/dev/null 2>&1 || true
    fi
    return 0
}

# A plain SIGUSR2 reload keeps the config path the process started with. When
# Waybar started on a legacy file, restart it with the managed paths instead.
refresh_waybar() {
    local conf="$REAL_HOME/.config/waybar/config.jsonc"
    local style="$REAL_HOME/.config/waybar/style.css"
    local pid cmd

    (( EUID == 0 )) && return 0
    pid="$(pgrep -x waybar | head -n1)" || return 0
    cmd="$(tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null || true)"

    if [[ $cmd == *"$conf"* ]]; then
        pkill -SIGUSR2 waybar 2>/dev/null || true
        info "Waybar reloaded"
        return 0
    fi

    if [[ -z ${WAYLAND_DISPLAY:-} && -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        warn "Waybar uses a legacy config path; restart it after the next login"
        return 0
    fi

    warn "Waybar is running with a legacy config path; restarting it"
    pkill -x waybar 2>/dev/null || true
    for _ in {1..20}; do
        pgrep -x waybar >/dev/null 2>&1 || break
        sleep 0.1
    done
    if pgrep -x waybar >/dev/null 2>&1; then
        # The old instance survived the kill; starting a second one would
        # stack bars on the screen. Leave it alone and say so.
        warn "Waybar did not stop; leaving the running instance in place"
        return 0
    fi
    if command -v uwsm >/dev/null 2>&1; then
        (setsid uwsm app -- waybar -c "$conf" -s "$style" >/dev/null 2>&1 &)
    else
        (setsid waybar -c "$conf" -s "$style" >/dev/null 2>&1 &)
    fi
    info "Waybar restarted with the managed config"
}

# External-monitor control over DDC/CI needs the i2c group: /dev/i2c-* is
# root:i2c and ddcutil cannot open it as a normal user. Idempotent; takes
# effect on the next login.
ensure_i2c_group() {
    command -v ddcutil >/dev/null 2>&1 || return 0

    local user="${SUDO_USER:-$USER}"
    if grep -qx i2c <<< "$(id -nG "$user" 2>/dev/null | tr ' ' '\n')"; then
        return 0
    fi
    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} usermod -aG i2c $user"
        return 0
    fi
    if (( EUID == 0 )); then
        usermod -aG i2c "$user" &&
            ok "added $user to the i2c group (log in again to control external monitors)"
    elif command -v sudo >/dev/null 2>&1; then
        sudo usermod -aG i2c "$user" &&
            ok "added $user to the i2c group (log in again to control external monitors)"
    else
        warn "add $user to the i2c group: sudo usermod -aG i2c $user"
    fi
}

install_selected_modules() {
    local name
    TERMINAL_APP=""
    TERMINAL_SERVICE=""
    if TERMINAL_APP="$(selected_terminal)"; then
        TERMINAL_SERVICE="$(terminal_service_for "$TERMINAL_APP")"
    else
        TERMINAL_APP=""
        warn "no supported terminal found; KDE TerminalApplication is left empty"
    fi

    # Cursor settings must be written before uwsm/theming render their templates.
    if [[ " ${MODULES[*]} " == *" cursor "* ]]; then
        install_cursor
    fi

    if [[ " ${MODULES[*]} " == *" split-monitor-workspaces "* ]]; then
        require_hypr_version
    fi

    for name in "${MODULES[@]}"; do
        if [[ ! -d $DOTFILES_DIR/modules/$name ]]; then
            die "unknown module: $name"
        fi
        info "module: $name"
        install_module_files "$name"
        case "$name" in
            hypr)      render_monitors ;;
            uwsm)      render_uwsm ;;
            mouse-sensitivity)
                copy_file "$DOTFILES_DIR/hosts/$HOST_NAME/input.lua" "$REAL_HOME/.config/hypr/input.lua" 0644
                ;;
        esac
    done

    if [[ " ${MODULES[*]} " == *" waybar "* ]]; then
        cleanup_legacy_waybar_config
    fi

    if [[ " ${MODULES[*]} " == *" hypr "* && " ${MODULES[*]} " != *" split-monitor-workspaces "* ]]; then
        cleanup_split_monitor_plugin
    fi

    # Units of deselected modules can never start; clear the stale ones.
    cleanup_deselected_module_units

    if [[ " ${MODULES[*]} " == *" hypr "* ]]; then
        ensure_i2c_group
    fi

    # Not tied to hypr: a fresh install should always have a wallpaper.
    install_default_wallpaper || true
    if [[ " ${MODULES[*]} " == *" matugen "* ]]; then
        generate_theme_if_possible || true
    fi

    # fish_plugins lists Tide; fisher installs the prompt plugins.
    if [[ " ${MODULES[*]} " == *" fish "* ]]; then
        if (( DRY_RUN )); then
            log "${C_DIM}[dry-run]${C_RESET} fish -c 'fisher update'"
        elif command -v fish >/dev/null 2>&1 && fish -c 'type -q fisher' >/dev/null 2>&1; then
            info "installing fish plugins (fisher update)"
            fish -c 'fisher update' || warn "fisher update failed; run 'fish -c fisher update' later"
        else
            warn "fish/fisher not installed; Tide was not installed"
        fi
    fi

    # install_module_files wrote the default hypridle template. Re-apply the
    # saved profile so a custom one survives, and restart hypridle so the
    # running daemon picks up the new listeners instead of the old file.
    if [[ " ${MODULES[*]} " == *" idle "* ]]; then
        run bash "$DOTFILES_DIR/modules/idle/home/.local/bin/idle-tune.sh" apply ||
            warn "could not apply the idle profile; run idle-tune.sh apply later"
    fi
}

setup_stage() {
    local label="$1"
    shift
    if ! tui_confirm "$label" yes; then
        info "step skipped"
        return 0
    fi
    "$@" || {
        local rc=$?
        warn "setup stopped after: $label"
        return "$rc"
    }
}

# Resolve module dependencies (REQUIRES=... in module.conf) and hypr, the base
# for the workspace and mouse modules.
resolve_module_requirements() {
    local name req
    for name in "${MODULES[@]}"; do
        load_module_conf "$DOTFILES_DIR/modules/$name/module.conf"
        for req in "${REQUIRES[@]:-}"; do
            [[ -n $req ]] || continue
            if [[ " ${MODULES[*]} " != *" $req "* ]]; then
                MODULES+=("$req")
            fi
        done
    done

    for name in workspaces-split split-monitor-workspaces mouse-sensitivity; do
        if [[ " ${MODULES[*]} " == *" $name "* && " ${MODULES[*]} " != *" hypr "* ]]; then
            MODULES+=(hypr)
        fi
    done
}

install_config_files() {
    select_modules
    resolve_module_requirements
    ((${#MODULES[@]})) || die "no modules selected"

    # Live state is upgraded before any configuration file is written.
    run_migrations
    maybe_create_snapshot
    install_selected_modules
}

install_packages_stage() {
    select_categories
    select_apps

    # A selected module carries its own package requirements. This keeps the
    # configuration stage useful without a second package pick.
    add_module_packages

    install_packages
}

install_module_packages_stage() {
    add_module_packages
    install_packages
}

# Configuration stage used by the first-run setup: module packages first, then
# the files they support, then the shared finishing steps.
install_configuration_stage() {
    select_modules
    resolve_module_requirements
    SELECTED_APPLICATIONS=()
    install_module_packages_stage
    install_config_files
    finish_install
}

finish_install() {
    refresh_desktop_database
    if (( !DRY_RUN )); then
        enable_services
        refresh_waybar
    fi
}

# Optional component names as arguments; none means every system component.
system_configs_stage() {
    # shellcheck disable=SC2034 # read by lib/system.sh
    SYSTEM_COMPONENTS=("$@")
    kernel_report
    printf '\n'
    install_system_configs
}

# /etc and [multilib] need root. install.sh is source-safe: sourcing it only
# defines the functions and setup globals, it does not run the main flow.
run_stage_as_root() {
    sudo bash -c '
        script="$1"
        host="$2"
        gpu="$3"
        shift 3
        # shellcheck source=/dev/null
        source "$script"
        HOST_NAME="$host"
        GPU_PROFILE="$gpu"
        init_setup
        "$@"
    ' _ "$DOTFILES_DIR/install.sh" "$HOST_NAME" "$GPU_PROFILE" "$@"
}

run_setup() {
    info "First-time setup: repositories -> packages -> configuration -> system -> kernel"
    # Step 1 installs the chosen packages only; the module packages come with
    # the configuration stage below.
    MODULES=()

    # A fresh machine has [multilib] commented out; every lib32-* package would
    # fail with "target not found". Do this before the package picker.
    if ! multilib_enabled; then
        if (( DRY_RUN || EUID == 0 )); then
            setup_stage "Repositories — enable [multilib] and refresh the package database?" \
                prepare_repositories || return $?
        else
            setup_stage "Repositories — enable [multilib] and refresh the package database (sudo)?" \
                run_stage_as_root prepare_repositories || return $?
        fi
    else
        info "multilib is already enabled; repositories step skipped"
    fi

    setup_stage "Step 1/4: packages — choose categories and applications?" \
        install_packages_stage || return $?
    setup_stage "Step 2/4: configuration files — packages, dotfiles and user services?" \
        install_configuration_stage || return $?

    if (( DRY_RUN || EUID == 0 )); then
        setup_stage "Step 3/4: system configuration — review /etc files one by one?" \
            system_configs_stage || return $?
    else
        setup_stage "Step 3/4: system configuration — review /etc files one by one (sudo)?" \
            run_stage_as_root system_configs_stage || return $?
    fi

    setup_stage "Step 4/4: kernel — detect the CPU level and install a matching kernel?" \
        install_kernel || return $?

    ok "first-time setup finished"
}

add_module_packages() {
    local name pkg
    for name in "${MODULES[@]}"; do
        load_module_conf "$DOTFILES_DIR/modules/$name/module.conf"
        for pkg in "${PACKAGES[@]:-}"; do
            [[ -n $pkg ]] || continue
            # Hardware-gated packages (brightnessctl without a backlight) are
            # not needed on this host; doctor skips them the same way.
            module_pkg_needs "$pkg" || continue
            if ! grep -Fxq -- "$pkg" <<< "$(printf '%s\n' "${SELECTED_APPLICATIONS[@]:-}")"; then
                SELECTED_APPLICATIONS+=("$pkg")
            fi
        done
    done
}
