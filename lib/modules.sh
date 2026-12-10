# shellcheck shell=bash
# Module selection for the installer. Modules are part of the system: every
# module installs by default; only hardware that cannot run a module skips it.
[[ -n ${_DOTFILES_MODULES_LIB:-} ]] && return 0
_DOTFILES_MODULES_LIB=1

# Fill MODULES with the modules to install. An explicit MODULES_ARG narrows
# the list to the requested names; without it every module is included. OPTIONAL no longer
# excludes a module — the control center toggles features instead (task 105) —
# and the workspace variants install unconditionally: which one runs is
# decided at runtime by the plugin symlink, not at install time.
select_modules() {
    MODULES=()
    if [[ -n $MODULES_ARG ]]; then
        IFS=',' read -r -a MODULES <<<"$MODULES_ARG"
        return 0
    fi

    local dir name
    for dir in "$DOTFILES_DIR"/modules/*/; do
        name="$(basename "$dir")"
        [[ -r $dir/module.conf ]] || continue
        # The lid module has no meaning on a desktop host.
        [[ $name == lid && ${HOST_NAME:-} != laptop ]] && continue
        # Battery warnings need battery hardware.
        if [[ $name == battery ]] && ! compgen -G "/sys/class/power_supply/BAT*" >/dev/null 2>&1; then
            continue
        fi
        MODULES+=("$name")
    done
}
