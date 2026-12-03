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

    # Set GTK dark mode defaults
    log_info "Applying GTK dark mode settings"
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null
    gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark' 2>/dev/null
    gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null
    log_success "GTK theming applied"

    # Create XDG user directories
    xdg-user-dirs-update 2>/dev/null
    log_success "XDG user directories created"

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
