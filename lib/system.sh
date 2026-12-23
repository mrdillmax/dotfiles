# shellcheck shell=bash
# Installation of /etc files. The files are applied without per-file
# confirmation (backups, validation and rollback stay); the one explicit
# choice is the mitigations=off kernel option. The run then enables the
# selected services and regenerates GRUB and the initramfs when their files
# were installed.
[[ -n ${_DOTFILES_SYSTEM:-} ]] && return 0
_DOTFILES_SYSTEM=1

# shellcheck source=lib/dns.sh
source "$DOTFILES_DIR/lib/dns.sh"
# shellcheck source=lib/dns_config.sh
source "$DOTFILES_DIR/lib/dns_config.sh"
# shellcheck source=lib/firewall.sh
source "$DOTFILES_DIR/lib/firewall.sh"

# Optional filter: SYSTEM_COMPONENTS=(dns zram ...). Empty means "everything".
if [[ -z ${SYSTEM_COMPONENTS+x} ]]; then
    SYSTEM_COMPONENTS=()
fi

system_component_all() {
    ((${#SYSTEM_COMPONENTS[@]} == 0))
}

system_component_wanted() {
    local component="$1" item
    system_component_all && return 0
    for item in "${SYSTEM_COMPONENTS[@]}"; do
        [[ $item == "$component" ]] && return 0
    done
    return 1
}

system_rel_component() {
    case "$1" in
        unbound/*|pihole/*|networkmanager/*|wait-iface/*|resolv.conf) printf 'dns' ;;
        zram/*)                                           printf 'zram' ;;
        cpupower/*)                                       printf 'cpupower' ;;
        systemd/*|services/*)                    printf 'services' ;;
        grub/*|mkinitcpio/*|modprobe/*)                   printf 'grub' ;;
        pacman/*|makepkg/*)                               printf 'pacman' ;;
        ram-cache/*)                                      printf 'ram' ;;
        hdd-power/*)                                      printf 'hdd' ;;
    esac
}

system_file_map() {
    local root="$DOTFILES_DIR/system"
    local src rel component

    while IFS= read -r src; do
        rel="${src#"$root"/}"
        component="$(system_rel_component "$rel")"
        if [[ -n $component ]] && ! system_component_wanted "$component"; then
            continue
        fi
        case "$rel" in
            README.md|*/README.md|services/services.conf|pacman/pacman.conf.preset|makepkg/makepkg.conf.preset|pihole/adlists.txt|pihole/pihole.toml.example|grub/themes/*/licenses/*)
                continue
                ;;
            unbound/pi-hole.conf)            printf '%s\t%s\t%s\n' "$src" "$(dns_unbound_conf_path)" "0644" ;;
            pihole/dotfiles-dnsmasq.conf)    printf '%s\t%s\t%s\n' "$src" "/etc/dnsmasq.d/dotfiles.conf" "0644" ;;
            wait-iface/wait-iface.sh)        printf '%s\t%s\t%s\n' "$src" "/usr/local/bin/wait-iface.sh" "0755" ;;
            zram/99-dotfiles.conf)           printf '%s\t%s\t%s\n' "$src" "/etc/systemd/zram-generator.conf.d/99-dotfiles.conf" "0644" ;;
            cpupower/cpupower)               printf '%s\t%s\t%s\n' "$src" "/etc/default/cpupower" "0644" ;;
            ram-cache/*)                     printf '%s\t%s\t%s\n' "$src" "/etc/sysctl.d/${rel#ram-cache/}" "0644" ;;
            pacman/hooks/*)                  printf '%s\t%s\t%s\n' "$src" "/etc/pacman.d/hooks/${rel#pacman/hooks/}" "0644" ;;
            networkmanager/dns.conf)         printf '%s\t%s\t%s\n' "$src" "/etc/NetworkManager/conf.d/dns.conf" "0644" ;;
            networkmanager/rc-manager.conf)  printf '%s\t%s\t%s\n' "$src" "/etc/NetworkManager/conf.d/rc-manager.conf" "0644" ;;
            resolv.conf)                     printf '%s\t%s\t%s\n' "$src" "/etc/resolv.conf" "0644" ;;
            systemd/*)                       printf '%s\t%s\t%s\n' "$src" "/etc/systemd/system/${rel#systemd/}" "0644" ;;
            grub/99-dotfiles.cfg)
                if [[ ${GPU_PROFILE:-} == nvidia || ${GPU_PROFILE:-} == hybrid ]]; then
                    printf '%s\t%s\t%s\n' "$src" "/etc/default/grub.d/99-dotfiles.cfg" "0644"
                fi
                ;;
            grub/themes/*)
                # The theme is only enabled through the drop-in above, which
                # nvidia/hybrid profiles get; other profiles skip the files.
                if [[ ${GPU_PROFILE:-} == nvidia || ${GPU_PROFILE:-} == hybrid ]]; then
                    printf '%s\t%s\t%s\n' "$src" "/boot/grub/themes/${rel#grub/themes/}" "0644"
                fi
                ;;
            mkinitcpio/99-dotfiles.conf)
                if [[ ${GPU_PROFILE:-} == nvidia || ${GPU_PROFILE:-} == hybrid ]]; then
                    printf '%s\t%s\t%s\n' "$src" "/etc/mkinitcpio.conf.d/99-dotfiles.conf" "0644"
                fi
                ;;
            modprobe/nvidia.conf)
                if [[ ${GPU_PROFILE:-} == nvidia || ${GPU_PROFILE:-} == hybrid ]]; then
                    printf '%s\t%s\t%s\n' "$src" "/etc/modprobe.d/nvidia.conf" "0644"
                fi
                ;;
            modprobe/*)                      printf '%s\t%s\t%s\n' "$src" "/etc/modprobe.d/${rel#modprobe/}" "0644" ;;
            hdd-power/bin/*)                 printf '%s\t%s\t%s\n' "$src" "/usr/local/sbin/${rel#hdd-power/bin/}" "0755" ;;
            hdd-power/conf/*)                printf '%s\t%s\t%s\n' "$src" "/etc/dotfiles/${rel#hdd-power/conf/}" "0644" ;;
            hdd-power/sudoers/*)             printf '%s\t%s\t%s\n' "$src" "/etc/sudoers.d/${rel#hdd-power/sudoers/}" "0440" ;;
            hdd-power/udev/*)                printf '%s\t%s\t%s\n' "$src" "/etc/udev/rules.d/${rel#hdd-power/udev/}" "0644" ;;
            *)                               printf 'warning: unmapped system file: %s\n' "$rel" >&2 ;;
        esac
    done < <(find "$root" -type f | sort)
}

# Render the GRUB drop-in with mitigations=off appended to the kernel command
# line. The repo file stays flag-free: the option disables CPU vulnerability
# mitigations (performance versus security), so it only enters the installed
# copy after an explicit yes. Prints the path of the rendered temp file.
render_system_grub_mitigations() {
    local src="$1" tmp
    tmp="$(mktemp)"
    sed 's/^\(GRUB_CMDLINE_LINUX_DEFAULT="[^"]*\)"/\1 mitigations=off"/' "$src" >"$tmp"
    printf '%s\n' "$tmp"
}

# Check a freshly installed file with the tool that will read it. A failure
# makes the caller restore the previous file instead of leaving a broken one.
system_conf_validate() {
    local dst="$1"

    case "$dst" in
        */unbound/*)
            if command -v unbound-checkconf >/dev/null 2>&1; then
                unbound-checkconf "$dst" >/dev/null 2>&1
            fi
            ;;
        *.sh|/usr/local/bin/*|/usr/local/sbin/*|/etc/default/grub.d/*.cfg|/etc/mkinitcpio.conf.d/*.conf)
            bash -n "$dst"
            ;;
        /etc/sudoers.d/*)
            if command -v visudo >/dev/null 2>&1; then
                visudo -cf "$dst" >/dev/null 2>&1
            fi
            ;;
        /etc/systemd/system/*.service|/etc/systemd/system/*.socket|\
        /etc/systemd/system/*.timer|/etc/systemd/system/*.path|\
        /etc/systemd/system/*.mount|/etc/systemd/system/*.target)
            if command -v systemd-analyze >/dev/null 2>&1; then
                systemd-analyze verify "$dst" >/dev/null 2>&1
            fi
            ;;
    esac
}

detect_default_iface() {
    command -v ip >/dev/null 2>&1 || return 1
    ip route show default 2>/dev/null |
        awk '{ for (i = 1; i <= NF; i++) if ($i == "dev") { print $(i + 1); exit } }'
}

valid_iface_name() {
    [[ $1 =~ ^[A-Za-z0-9_.:-]+$ ]]
}

resolve_iface() {
    local iface=""

    if [[ -n ${IFACE_ARG:-} ]]; then
        if ! valid_iface_name "$IFACE_ARG"; then
            warn "invalid interface name: $IFACE_ARG"
            return 1
        fi
        printf '%s\n' "$IFACE_ARG"
        return 0
    fi

    iface="$(detect_default_iface || true)"
    if [[ -z $iface ]] && [[ -t 0 ]]; then
        iface="$(tui_input "Network interface for Pi-hole" "")"
    fi

    if [[ -z $iface ]]; then
        warn "cannot determine the network interface; set IFACE_ARG or edit the file manually"
        return 1
    fi

    if ! valid_iface_name "$iface"; then
        warn "invalid interface name: $iface"
        return 1
    fi

    printf '%s\n' "$iface"
}

valid_login_name() {
    [[ $1 =~ ^[A-Za-z0-9._-]+$ ]]
}

resolve_autologin_user() {
    local user="${AUTOLOGIN_USER_ARG:-}"

    if [[ -z $user && -n ${SUDO_USER:-} ]]; then
        user="$SUDO_USER"
    fi
    if [[ -z $user ]]; then
        user="$(logname 2>/dev/null || true)"
    fi
    if [[ -z $user ]]; then
        user="$(id -un 2>/dev/null || true)"
    fi
    if [[ -z $user ]] && [[ -t 0 ]]; then
        user="$(tui_input "User for getty autologin" "")"
    fi

    if [[ -z $user ]]; then
        warn "cannot determine the autologin user; set AUTOLOGIN_USER_ARG"
        return 1
    fi
    if ! valid_login_name "$user"; then
        warn "invalid autologin user: $user"
        return 1
    fi
    if command -v getent >/dev/null 2>&1 && ! getent passwd "$user" >/dev/null; then
        warn "autologin user does not exist: $user"
        return 1
    fi

    printf '%s\n' "$user"
}

render_system_placeholders() {
    local src="$1" iface="${2:-}" user="${3:-}" tmp
    tmp="$(mktemp)"
    sed -e "s|@IFACE@|$iface|g" -e "s|@USER@|$user|g" "$src" >"$tmp"
    printf '%s\n' "$tmp"
}

# Build the merged pacman.conf: turn Color, ILoveCandy and ParallelDownloads
# on inside [options] (adding them when missing) and make sure [multilib] is
# enabled with its Include line. Everything else passes through untouched.
pacman_proposal() {
    local target="$1" nproc="$2"
    awk -v n="$nproc" '
        function flush_options() {
            if (!color_done) print "Color"
            if (!candy_done) print "ILoveCandy"
            if (!pd_done)    print "ParallelDownloads = " n
        }
        BEGIN {
            in_options = 0; in_multilib = 0
            color_done = 0; candy_done = 0; pd_done = 0
            multilib_done = 0; ml_inc_done = 0
        }
        /^\[options\][[:space:]]*$/ {
            in_options = 1
            print
            next
        }
        /^\[/ {
            if (in_options) {
                flush_options()
                in_options = 0
            }
            if ($0 ~ /^\[multilib\][[:space:]]*$/) {
                in_multilib = 1; multilib_done = 1
                print
                next
            }
            if ($0 ~ /^#[[:space:]]*\[multilib\][[:space:]]*$/) {
                in_multilib = 1; multilib_done = 1
                print "[multilib]"
                next
            }
            in_multilib = 0
            print
            next
        }
        in_options {
            if ($0 ~ /^#?[[:space:]]*Color[[:space:]]*$/) {
                if (!color_done) { print "Color"; color_done = 1 }
                next
            }
            if ($0 ~ /^#?[[:space:]]*ILoveCandy[[:space:]]*$/) {
                if (!candy_done) { print "ILoveCandy"; candy_done = 1 }
                next
            }
            if ($0 ~ /^#?[[:space:]]*ParallelDownloads[[:space:]]*=/) {
                if (!pd_done) { print "ParallelDownloads = " n; pd_done = 1 }
                next
            }
            print
            next
        }
        in_multilib {
            if ($0 ~ /^#?[[:space:]]*Include[[:space:]]*=/) {
                if (!ml_inc_done) {
                    print "Include = /etc/pacman.d/mirrorlist"
                    ml_inc_done = 1
                }
                next
            }
            print
            next
        }
        { print }
        END {
            if (in_options) flush_options()
            if (!multilib_done) {
                print ""
                print "[multilib]"
                print "Include = /etc/pacman.d/mirrorlist"
            }
        }
    ' "$target"
}

makepkg_proposal() {
    local target="$1" nproc="$2"
    awk -v n="$nproc" '
        BEGIN { done = 0 }
        /^[[:space:]]*#?[[:space:]]*MAKEFLAGS[[:space:]]*=/ {
            if (!done) {
                print "MAKEFLAGS=\"-j" n "\""
                done = 1
            }
            next
        }
        { print }
        END {
            if (!done) print "MAKEFLAGS=\"-j" n "\""
        }
    ' "$target"
}

merge_config() {
    local label="$1" target="$2" proposal="$3"

    [[ -r $target ]] || { warn "not found, skipping $label: $target"; return 0; }

    if cmp -s -- "$target" "$proposal"; then
        ok "$label already matches: $target"
        return 0
    fi

    log "Proposed changes to $target:"
    diff -u -- "$target" "$proposal" || true

    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} merge $label into $target"
        return 0
    fi

    if (( ASSUME_YES )) || [[ ! -t 0 ]]; then
        info "skipping $label merge in non-interactive mode"
        return 0
    fi

    backup_path "$target"
    install -m 0644 -- "$proposal" "$target"
    ok "merged $label into $target"
}

merge_pacman_conf() {
    local target="${1:-/etc/pacman.conf}"
    local tmp
    if [[ ! -r $target ]]; then
        warn "not found, skipping pacman.conf: $target"
        return 1
    fi
    tmp="$(mktemp)"
    pacman_proposal "$target" "$(nproc)" >"$tmp"
    merge_config "pacman.conf" "$target" "$tmp"
    rm -f -- "$tmp"
}

# True when pacman.conf contains an active [multilib] section.
multilib_enabled() {
    local conf="${1:-/etc/pacman.conf}"
    [[ -r $conf ]] || return 1
    awk '/^\[multilib\][[:space:]]*$/ { found = 1 } END { exit !found }' "$conf"
}

# First run: without [multilib] every lib32-* package fails with
# "target not found". Merge the preset, then refresh with -Syu; -Sy alone is a
# partial upgrade and is exactly what breaks the system.
prepare_repositories() {
    local conf="${1:-/etc/pacman.conf}"

    if [[ ! -r $conf ]]; then
        warn "not found: $conf"
        return 1
    fi

    if multilib_enabled "$conf"; then
        ok "multilib is already enabled; nothing to do"
        return 0
    fi

    info "enabling [multilib] in $conf and refreshing the database"
    if ! merge_pacman_conf "$conf"; then
        warn "cannot update $conf; package installs would fail"
        return 1
    fi

    if (( !DRY_RUN )) && ! multilib_enabled "$conf"; then
        warn "[multilib] is still disabled; package installs would fail"
        return 1
    fi

    run pacman -Syu
}

merge_makepkg_conf() {
    local target="${1:-/etc/makepkg.conf}"
    local tmp
    tmp="$(mktemp)"
    makepkg_proposal "$target" "$(nproc)" >"$tmp"
    merge_config "makepkg.conf" "$target" "$tmp"
    rm -f -- "$tmp"
}

enable_system_services() {
    local conf="$DOTFILES_DIR/system/services/services.conf"
    local service service_unit package note label
    local -a labels=() picked=() checked=()

    [[ -r $conf ]] || return 0

    if (( ASSUME_YES )) || [[ ! -t 0 ]]; then
        info "skipping system service selection (non-interactive)"
        return 0
    fi

    while IFS=$'\t' read -r service package note; do
        [[ -z $service || $service == \#* ]] && continue
        label="$service — $note (package: $package)"
        labels+=("$label")
        case "$service" in
            irqbalance|ananicy-cpp) checked+=("$label") ;;
        esac
    done <"$conf"

    ((${#labels[@]})) || return 0

    # shellcheck disable=SC2034 # read by tui_checklist_indexes
    TUI_CHECKED_ITEMS=("${checked[@]}")
    tui_checklist "System services to enable and start" "${labels[@]}"
    ((${#TUI_SELECTION[@]})) || { info "no system services selected"; return 0; }

    local line
    for line in "${TUI_SELECTION[@]}"; do
        picked+=("${line%% — *}")
    done

    if ! tui_confirm "Enable and start ${#picked[@]} system service(s)?" no; then
        warn "system services not enabled"
        return 0
    fi

    for service in "${picked[@]}"; do
        if [[ $service != *.* ]]; then
            service_unit="$service.service"
        else
            service_unit="$service"
        fi
        if ! systemctl list-unit-files "$service_unit" >/dev/null 2>&1; then
            warn "unit not found, skipping: $service"
            continue
        fi
        run systemctl enable --now "$service"
    done
}

# Use fish as the login shell, so getty autologin reaches the tty1 block in
# config.fish and starts Hyprland. Safe to run repeatedly.
set_login_shell_fish() {
    local user="${1:-}" shell current

    if [[ -z $user ]]; then
        user="$(resolve_autologin_user)" || return 0
    fi
    shell="$(command -v fish 2>/dev/null || true)"
    if [[ -z $shell ]]; then
        warn "fish is not installed; login shell unchanged"
        return 1
    fi
    current="$(getent passwd "$user" 2>/dev/null | cut -d: -f7)"
    if [[ $current == "$shell" ]]; then
        ok "login shell is already fish"
        return 0
    fi
    # Applied without a prompt: the autologin drop-in needs it to start the
    # desktop from tty1, and the question used to default to yes.
    run chsh -s "$shell" "$user" || { warn "could not change the login shell"; return 1; }
    ok "login shell set to $shell for $user"
}

install_system_configs() {
    if (( EUID != 0 )) && (( !DRY_RUN )); then
        die "system configs require root: run the System menu entry with sudo"
    fi

    local src dst mode tmp_src iface user prev_tmp repo_src rendered
    local count=0
    local boot_changed=0 dns_changed=0 zram_changed=0 hdd_changed=0
    local rows=()

    mapfile -t rows < <(system_file_map)
    if ((${#rows[@]} == 0)); then
        warn "no system files found"
        return 0
    fi

    # The vendored GRUB theme files are one unit: a partial set (a missing
    # font or icon) leaves GRUB pointing at a broken menu, so they are listed
    # as one line and install together, after the plain rows.
    local -a theme_rows=() plain_rows=()
    local theme_top="" row
    for row in "${rows[@]}"; do
        IFS=$'\t' read -r src dst mode <<<"$row"
        if [[ $dst == /boot/grub/themes/* ]]; then
            theme_rows+=("$row")
            if [[ -z $theme_top ]]; then
                theme_top="${dst#/boot/grub/themes/}"
                theme_top="${theme_top%%/*}"
            fi
        else
            plain_rows+=("$row")
        fi
    done

    info "The following files will be installed:"
    for row in "${plain_rows[@]}"; do
        IFS=$'\t' read -r src dst mode <<<"$row"
        printf '  %s -> %s\n' "$src" "$dst"
    done
    if ((${#theme_rows[@]})); then
        printf '  WinTux GRUB theme: %d files -> /boot/grub/themes/%s/\n' \
            "${#theme_rows[@]}" "$theme_top"
    fi
    rows=("${plain_rows[@]}" "${theme_rows[@]}")

    # The one explicit choice of this stage: mitigations=off disables CPU
    # vulnerability mitigations (performance versus security), so it is never
    # defaulted. It only applies when the GRUB drop-in is part of the run.
    local mitigations_off=0 ask_mitigations=0
    for row in "${rows[@]}"; do
        dst="${row#*$'\t'}"
        dst="${dst%%$'\t'*}"
        # Same pattern as the render step below: the question and the flag
        # must cover exactly the same drop-ins.
        [[ $dst == /etc/default/grub.d/*.cfg ]] && ask_mitigations=1
    done
    if (( ask_mitigations )); then
        # The prompt bypasses ASSUME_YES on purpose: an unattended run must
        # not silently trade mitigations for performance. Without a terminal
        # the answer is "no".
        local saved_assume_yes="$ASSUME_YES"
        ASSUME_YES=0
        if tui_confirm "Add mitigations=off to the kernel command line? It disables CPU vulnerability mitigations (performance versus security)." no; then
            mitigations_off=1
        fi
        ASSUME_YES="$saved_assume_yes"
    fi

    # DNS files are written even when the chain is currently broken: the point
    # of this run is to repair it. The chain is probed after the files are in
    # place and any remaining failure is reported as a warning.
    for row in "${rows[@]}"; do
        IFS=$'\t' read -r src dst mode <<<"$row"
        repo_src="$src"
        tmp_src=""

        if [[ $dst == /etc/NetworkManager/conf.d/* || $dst == /etc/resolv.conf ]]; then
            if [[ ! -e /etc/pihole/pihole.toml || ! -e /etc/unbound/unbound.conf ]]; then
                warn "skipping $dst: install and configure Pi-hole + Unbound first"
                continue
            fi
        fi

        iface=""
        user=""
        if grep -q '@IFACE@' "$src"; then
            if ! iface="$(resolve_iface)"; then
                warn "skipping $dst: no interface name"
                continue
            fi
        fi
        if grep -q '@USER@' "$src"; then
            if ! user="$(resolve_autologin_user)"; then
                warn "skipping $dst: no valid autologin user"
                continue
            fi
        fi
        if [[ -n $iface || -n $user ]]; then
            tmp_src="$(render_system_placeholders "$src" "$iface" "$user")"
            src="$tmp_src"
            if [[ -n $iface ]]; then
                info "rendered @IFACE@ as $iface for $dst"
            fi
            if [[ -n $user ]]; then
                info "rendered @USER@ as $user for $dst"
            fi
        fi

        if (( mitigations_off )) && [[ $dst == /etc/default/grub.d/*.cfg ]]; then
            # The repo drop-in stays flag-free; the explicit mitigations=off
            # choice only enters this installed copy.
            rendered="$(render_system_grub_mitigations "${tmp_src:-$src}")"
            [[ -n $tmp_src ]] && rm -f -- "$tmp_src"
            tmp_src="$rendered"
            src="$tmp_src"
            # A sed that matches nothing exits 0: verify the flag really
            # landed instead of claiming success over an unflagged file.
            if grep -q 'mitigations=off' "$src"; then
                info "rendered mitigations=off into $dst"
            else
                warn "the GRUB drop-in has no GRUB_CMDLINE_LINUX_DEFAULT line; mitigations=off was not added"
            fi
        fi

        # The drop-in points at root.hints; it must exist before
        # unbound-checkconf runs or a valid drop-in is rejected.
        if [[ $dst == "$(dns_unbound_conf_path)" ]]; then
            dns_root_hints_install "https://www.internic.net/domain/named.root" \
                || warn "could not refresh root hints before validating $dst"
            dns_unbound_ensure_include \
                || warn "the stock unbound.conf does not include conf.d; $dst may be ignored"
        fi

        LAST_BACKUP=""
        if [[ -e $dst ]]; then
            backup_path "$dst"
        fi

        if (( DRY_RUN )); then
            log "${C_DIM}[dry-run]${C_RESET} install $src -> $dst (mode $mode)"
        elif [[ $dst == "$(dns_unbound_conf_path)" ]]; then
            # unbound refuses to start on a bad drop-in; validate and roll back.
            verbose_cmd dns_write_unbound "$src" "$dst"
            dns_write_unbound "$src" "$dst" || continue
        else
            prev_tmp=""
            if [[ -e $dst ]]; then
                prev_tmp="$(mktemp)"
                cp -a -- "$dst" "$prev_tmp"
            fi
            mkdir -p "$(dirname "$dst")"
            verbose_cmd install -m "$mode" -- "$src" "$dst"
            install -m "$mode" -- "$src" "$dst"
            if ! system_conf_validate "$dst"; then
                warn "validation failed for $dst; restoring the previous file"
                if [[ -n $prev_tmp ]]; then
                    cp -a -- "$prev_tmp" "$dst"
                else
                    rm -f -- "$dst"
                fi
                rm -f -- "$prev_tmp"
                [[ -n $tmp_src ]] && rm -f -- "$tmp_src"
                continue
            fi
            [[ -n $prev_tmp ]] && rm -f -- "$prev_tmp"
            ok "installed $dst"
        fi
        if (( !DRY_RUN )); then
            record_managed system "$dst" "$repo_src" "$(file_digest "$src")" "$LAST_BACKUP"
        fi
        [[ -n $tmp_src ]] && rm -f -- "$tmp_src"
        case "$dst" in
            /etc/default/grub.d/*|/etc/mkinitcpio.conf.d/*) boot_changed=1 ;;
            /etc/systemd/zram-generator.conf.d/*) zram_changed=1 ;;
            /etc/udev/rules.d/*) hdd_changed=1 ;;
        esac
        dns_is_dns_file "$dst" && dns_changed=1
        count=$((count + 1))
    done

    printf '\n'
    if (( dns_changed )); then
        info "Configuring the Pi-hole + unbound chain"
        if command -v pihole-FTL >/dev/null 2>&1; then
            dns_pihole_apply || warn "could not apply the Pi-hole settings"
            dns_adlists_sync "$DOTFILES_DIR/system/pihole/adlists.txt" \
                || warn "could not update the adlists"
        else
            warn "pihole-FTL is not installed; Pi-hole settings were not applied"
        fi
    fi

    printf '\n'
    if system_component_wanted pacman; then
        merge_pacman_conf || warn "pacman.conf merge skipped"
        merge_makepkg_conf
    fi
    if system_component_wanted services; then
        enable_system_services
        enable_syncthing_user_service || true
        firewall_apply || warn "firewall policy was not applied"
        set_login_shell_fish || true
    fi

    printf '\n'
    info "Applying the changes"
    run systemctl daemon-reload || warn "daemon-reload failed"

    if (( zram_changed )); then
        run systemctl start systemd-zram-setup@zram0.service \
            || warn "could not start zram; check /etc/systemd/zram-generator.conf.d/99-dotfiles.conf"
    fi
    if (( hdd_changed )); then
        # The rule only fires on device events; apply to the disks already
        # attached so the first boot after install is not timer-less.
        run udevadm control --reload \
            || warn "udev rules were not reloaded"
        run /usr/local/sbin/dotfiles-hdd-power apply all \
            || warn "HDD power settings were not applied"
    fi
    if system_component_wanted cpupower; then
        run systemctl enable --now cpupower || warn "could not enable cpupower"
    fi
    if (( dns_changed )); then
        run systemctl restart NetworkManager || warn "could not restart NetworkManager"
        if systemctl list-unit-files unbound.service >/dev/null 2>&1; then
            run systemctl restart unbound || warn "could not restart unbound"
        fi
        if command -v pihole >/dev/null 2>&1; then
            dns_pihole_restart || warn "could not restart Pi-hole DNS"
        fi
        if (( ! DRY_RUN )); then
            if dns_chain_ok; then
                ok "resolver chain is healthy"
            else
                warn "resolver chain still has problems:"
                while IFS= read -r row; do
                    [[ -n $row ]] && warn "  $row"
                done < <(dns_failures)
                dns_emergency_help
            fi
        fi
    fi
    if (( boot_changed )); then
        if command -v grub-mkconfig >/dev/null 2>&1; then
            run grub-mkconfig -o /boot/grub/grub.cfg || warn "grub-mkconfig failed"
        else
            warn "grub-mkconfig is not installed; GRUB was not regenerated"
        fi
        if command -v mkinitcpio >/dev/null 2>&1; then
            run mkinitcpio -P || warn "mkinitcpio failed"
        else
            warn "mkinitcpio is not installed; initramfs was not rebuilt"
        fi
    fi

    # Backups created as root should remain readable by the invoking user.
    if [[ -n ${SUDO_USER:-} && -d $BACKUP_DIR ]]; then
        chown -R "$SUDO_UID:$SUDO_GID" "$BACKUP_DIR" 2>/dev/null || true
    fi
}
