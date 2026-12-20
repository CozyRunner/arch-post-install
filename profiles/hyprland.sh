#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Module: hyprland.sh
# Description: Orchestrates the Hyprland desktop environment setup.
#              Integrates packages, services, and dotfiles specifically for
#              the Hyprland workflow.
# ──────────────────────────────────────────────────────────────────────────────

# /**
#  * setup_hyprland()
#  * Orchestrates the full Hyprland environment installation.
#  * Calls packages, services, and dotfiles modules using config/hyprland.yaml.
#  */
setup_hyprland() {

    # Config-driven step: refuse to run on a mis-parsed config rather
    # than silently operating on an empty one.
    require_yaml_parser || return 1
    local config="${CONFIG_DIR}/hyprland.yaml"

    log_step "Setting up Hyprland environment"

    # Install Hyprland-specific packages
    install_packages_from_config "${config}"

    # Enable Hyprland-specific services
    enable_services_from_config "${config}"

    # Deploy dotfiles listed in hyprland.yaml
    deploy_dotfiles_from_config "${config}"

    # ── Hyprland-specific post-setup ──────────────────────────────────────────

    # Set GTK dark/light mode defaults safely (TTY sessions may lack D-Bus)
    local user_cfg="${CONFIG_DIR}/user.yaml"
    [[ -f "${CONFIG_DIR}/user.local.yaml" ]] && user_cfg="${CONFIG_DIR}/user.local.yaml"
    local user_scheme="" user_mode=""
    if [[ -f "${user_cfg}" ]]; then
        user_scheme="$(yaml_value "${user_cfg}" "theme.scheme" 2>/dev/null || true)"
        user_mode="$(yaml_value "${user_cfg}" "theme.mode" 2>/dev/null || true)"
    fi

    local target_color_scheme="prefer-dark" target_gtk_theme="Adwaita-dark" target_icon_theme="Papirus-Dark"
    if [[ "${user_mode}" == "light" ]]; then
        target_color_scheme="prefer-light"
        target_gtk_theme="Adwaita"
        target_icon_theme="Papirus-Light"
    fi
    if [[ -x "${DOTFILES_DIR}/hypr/scripts/sync_theme.sh" ]]; then
        local resolved_icons=""
        resolved_icons="$(bash "${DOTFILES_DIR}/hypr/scripts/sync_theme.sh" --icon-theme "${user_scheme:-glassmorphism}" "${user_mode:-dark}" 2>/dev/null || true)"
        [[ -n "${resolved_icons}" ]] && target_icon_theme="${resolved_icons}"
    fi

    if command -v gsettings &>/dev/null; then
        log_info "Applying GTK theme defaults (${target_color_scheme}, icons: ${target_icon_theme})"
        local gtk_ok=true
        if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
            gsettings set org.gnome.desktop.interface color-scheme "${target_color_scheme}" 2>/dev/null || gtk_ok=false
            gsettings set org.gnome.desktop.interface gtk-theme "${target_gtk_theme}" 2>/dev/null || gtk_ok=false
            gsettings set org.gnome.desktop.interface icon-theme "${target_icon_theme}" 2>/dev/null || true
        elif command -v dbus-run-session &>/dev/null; then
            dbus-run-session -- bash -c '
                gsettings set org.gnome.desktop.interface color-scheme "$1"
                gsettings set org.gnome.desktop.interface gtk-theme "$2"
                gsettings set org.gnome.desktop.interface icon-theme "$3"
            ' _ "${target_color_scheme}" "${target_gtk_theme}" "${target_icon_theme}" 2>/dev/null || gtk_ok=false
        else
            gtk_ok=false
        fi
        if [[ "${gtk_ok}" == true ]]; then
            log_success "GTK theming applied"
        else
            log_warn "No active D-Bus session; GTK settings will apply on first Hyprland login"
        fi
    fi

    # Pre-populate out-of-tree theme cache (~/.cache/arch-theme/)
    if [[ -n "${user_scheme}" || -n "${user_mode}" ]] && [[ -f "${DOTFILES_DIR}/hypr/scripts/toggle_theme.sh" ]]; then
        log_info "Applying user theme preference (${user_mode:-dark} / ${user_scheme:-default})"
        bash "${DOTFILES_DIR}/hypr/scripts/toggle_theme.sh" "${user_mode:-dark}" "${user_scheme:-default}" 2>/dev/null \
            || log_warn "Could not apply user theme preference (continuing)"
    elif [[ -f "${DOTFILES_DIR}/hypr/scripts/sync_theme.sh" ]]; then
        bash "${DOTFILES_DIR}/hypr/scripts/sync_theme.sh" --init 2>/dev/null \
            || log_warn "Could not initialize theme cache (will initialize on Hyprland start)"
    fi

    # Apply local user keybinding overrides when config/user.local.yaml is present
    if [[ -f "${CONFIG_DIR}/user.local.yaml" && -f "${DOTFILES_DIR}/hypr/scripts/generate_user_bindings.sh" ]]; then
        log_info "Generating keybinding overrides from config/user.local.yaml"
        USER_CONFIG="${CONFIG_DIR}/user.local.yaml" bash "${DOTFILES_DIR}/hypr/scripts/generate_user_bindings.sh" 2>/dev/null \
            || log_warn "Could not generate user keybinding overrides"
    fi

    # Create XDG user directories
    if command -v xdg-user-dirs-update &>/dev/null; then
        xdg-user-dirs-update 2>/dev/null || log_warn "xdg-user-dirs-update returned non-zero"
        log_success "XDG user directories created"
    fi

    # Setup display manager if declared (none | sddm | greetd)
    local dm="${DISPLAY_MANAGER:-$(yaml_value "${config}" "display_manager" 2>/dev/null || echo "none")}"
    case "${dm}" in
        sddm)
            log_step "Configuring SDDM display manager"
            if run_logged sudo pacman -S --needed --noconfirm sddm; then
                run_logged sudo systemctl enable sddm.service || log_warn "Could not enable sddm.service"
                log_success "SDDM display manager configured"
            else
                log_warn "Failed to install sddm (continuing)"
            fi
            ;;
        greetd)
            log_step "Configuring greetd display manager"
            if run_logged sudo pacman -S --needed --noconfirm greetd greetd-tuigreet; then
                run_logged sudo systemctl enable greetd.service || log_warn "Could not enable greetd.service"
                log_success "greetd display manager configured"
            else
                log_warn "Failed to install greetd (continuing)"
            fi
            ;;
        none|"")
            log_debug "Display manager skipped (display_manager: none)"
            ;;
        *)
            log_warn "Unknown display_manager '${dm}' in ${config} (expected: none, sddm, greetd)"
            ;;
    esac

    # Setup KWallet
    setup_kwallet

    log_success "Hyprland setup complete"
    if [[ "${dm}" == "sddm" || "${dm}" == "greetd" ]]; then
        log_info "Reboot or select Hyprland from your display manager (${dm}) to start."
    else
        log_info "Launch Hyprland from TTY (e.g. 'Hyprland') or enable a display manager (sddm/greetd)."
    fi
}
