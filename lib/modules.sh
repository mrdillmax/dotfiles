# shellcheck shell=bash
# Module selection for the installer. Modules are part of the system: every
# module installs by default; only hardware that cannot run a module skips it.
[[ -n ${_DOTFILES_MODULES_LIB:-} ]] && return 0
_DOTFILES_MODULES_LIB=1

# Fill MODULES with the modules to install. An explicit MODULES_ARG narrows
# the list to the requested names; without it every module is included.
# OPTIONAL=1 marks a feature the control center can toggle; it never excludes
# a module. The workspace variants install unconditionally: which one runs is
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

# The backlight class directory; a test seam (tests/AGENTS.md) like BAT_DIR in
# battery-alert.sh.
BACKLIGHT_SYSFS="${BACKLIGHT_SYSFS:-/sys/class/backlight}"

# module_pkg_needs <pkg>: 0 when this host needs <pkg>; 1 when the package's
# hardware is absent. module.conf lists what a module needs on a full host;
# hosts without the hardware neither install nor are checked for the package.
# brightnessctl drives the internal panel: a backlight-less desktop controls
# external monitors over DDC/CI (ddcutil) instead and never needs it.
module_pkg_needs() {
    case "$1" in
        brightnessctl)
            compgen -G "$BACKLIGHT_SYSFS/*" >/dev/null 2>&1 || return 1
            ;;
    esac
    return 0
}
