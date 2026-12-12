#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Module: flatpak.sh
# Description: Installs Flatpak, configures Flathub + Wayland/GTK overrides,
#              and installs declared Flatpak applications.
# ──────────────────────────────────────────────────────────────────────────────

_flatpak_scope_flag() {
    case "${FLATPAK_SCOPE:-system}" in
        user|--user) echo "--user" ;;
        *)           echo "--system" ;;
    esac
}

is_flatpak_installed() {
    flatpak info "$1" &>/dev/null 2>&1
}

configure_flatpak_overrides() {
    command -v flatpak &>/dev/null || return 0

    local scope_flag
    scope_flag="$(_flatpak_scope_flag)"
    local -a cmd=(flatpak override)
    if [[ "${scope_flag}" == "--user" ]]; then
        cmd+=(--user)
    else
        cmd=(sudo flatpak override --system)
    fi

    log_info "Applying global Flatpak Wayland and GTK/icon theme overrides (${scope_flag})"
    if run_logged "${cmd[@]}" \
        --socket=wayland \
        --env=QT_QPA_PLATFORM="wayland;xcb" \
        --filesystem=xdg-data/themes:ro \
        --filesystem=xdg-data/icons:ro \
        --filesystem="$HOME/.config/gtk-3.0:ro" \
        --filesystem="$HOME/.config/gtk-4.0:ro"; then
        log_success "Flatpak overrides configured"
    else
        log_warn "Could not apply Flatpak overrides (non-fatal)"
    fi
}

install_flatpaks_from_config() {

    # Config-driven step: refuse to run on a mis-parsed config rather
    # than silently operating on an empty one.
    require_yaml_parser || return 1
    local config="$1"

    if [[ ! -f "${config}" ]]; then
        log_error "Config file not found: ${config}"
        return 1
    fi

    local scope_flag
    scope_flag="$(_flatpak_scope_flag)"

    # Ensure Flatpak is installed
    if ! command -v flatpak &>/dev/null; then
        log_info "Installing Flatpak..."
        if ! run_logged sudo pacman -S --needed --noconfirm flatpak; then
            log_error "Failed to install flatpak"
            return 1
        fi
    fi

    # Add Flathub if not already present
    if ! flatpak remotes "${scope_flag}" --columns=name 2>/dev/null | grep -qx "flathub"; then
        log_info "Adding Flathub remote (${scope_flag})..."
        local -a remote_cmd=(flatpak remote-add "${scope_flag}" --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo)
        [[ "${scope_flag}" == "--system" ]] && remote_cmd=(sudo "${remote_cmd[@]}")
        if run_logged "${remote_cmd[@]}"; then
            log_success "Flathub remote added"
        else
            log_warn "Failed to add Flathub remote"
            declare -F record_install_warning &>/dev/null && record_install_warning "Flathub remote setup failed"
        fi
    fi

    # Parse and install Flatpak packages
    local -a flatpak_pkgs=()
    while IFS= read -r pkg; do
        [[ -n "${pkg}" && ! "${pkg}" =~ ^# ]] && flatpak_pkgs+=("${pkg}")
    done < <(yaml_list "${config}" "packages.flatpak")

    if [[ ${#flatpak_pkgs[@]} -eq 0 ]]; then
        log_debug "No Flatpak packages found in ${config}"
        return 0
    fi

    log_step "Installing ${#flatpak_pkgs[@]} Flatpak packages (${scope_flag})"

    local -a to_install=()
    for pkg in "${flatpak_pkgs[@]}"; do
        if is_flatpak_installed "${pkg}"; then
            log_debug "Already installed: ${pkg}"
        else
            to_install+=("${pkg}")
        fi
    done

    if [[ ${#to_install[@]} -gt 0 ]]; then
        log_info "Flatpaks to install: ${to_install[*]}"
        local -a install_cmd=(flatpak install "${scope_flag}" -y flathub "${to_install[@]}")
        [[ "${scope_flag}" == "--system" ]] && install_cmd=(sudo "${install_cmd[@]}")
        if run_logged "${install_cmd[@]}"; then
            log_success "Flatpak packages installed"
        else
            log_warn "Some Flatpak packages may have failed"
            declare -F record_install_warning &>/dev/null && record_install_warning "Some Flatpak packages failed (${config##*/})"
        fi
    else
        log_success "All Flatpak packages already installed"
    fi
}

setup_flatpak() {
    log_step "Setting up Flatpak"
    local config_base="${CONFIG_DIR}/base.yaml"
    local config_profile="${CONFIG_DIR}/${PROFILE:-hyprland}.yaml"

    install_flatpaks_from_config "${config_base}"
    [[ -f "${config_profile}" && "${config_profile}" != "${config_base}" ]] && install_flatpaks_from_config "${config_profile}"
    configure_flatpak_overrides
}
