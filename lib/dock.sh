# shellcheck shell=bash
# Repository copy of the external/dock monitor layout: the choice is stored
# in hosts/<host>/monitor-profiles.conf and copied to
# ~/.config/hypr/monitor-profiles.conf for monitor-profiles.sh.
[[ -n ${_DOTFILES_DOCK:-} ]] && return 0
_DOTFILES_DOCK=1

repo_dock_conf() {
    printf '%s/hosts/%s/monitor-profiles.conf' "$DOTFILES_DIR" "$HOST_NAME"
}

# Copy the repository layout to ~/.config/hypr/monitor-profiles.conf.
install_dock_conf() {
    local conf live

    conf="$(repo_dock_conf)"
    live="${XDG_CONFIG_HOME:-$REAL_HOME/.config}/hypr/monitor-profiles.conf"

    if [[ ! -r $conf ]]; then
        log "no dock layout configured; monitor-profiles.sh will use right"
        return 0
    fi
    copy_file "$conf" "$live" 0644
}
