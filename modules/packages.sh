#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Module: packages.sh
# Description: Handles software installation via pacman and yay.
#              Automatically detects already installed packages to skip them.
# ──────────────────────────────────────────────────────────────────────────────

# /**
#  * is_installed()
#  * Checks if a specific package is installed on the system.
#  * @param {string} pkg - Package name.
#  */
is_installed() {
    pacman -Q "$1" &>/dev/null
}

# /**
#  * install_packages_from_config()
#  * Parses a YAML configuration file and installs listed pacman and AUR packages.
#  * @param {string} config - Path to the YAML config file.
#  */
install_packages_from_config() {

    # Config-driven step: refuse to run on a mis-parsed config rather
    # than silently operating on an empty one.
    require_yaml_parser || return 1
    local config="$1"

    if [[ ! -f "${config}" ]]; then
        log_error "Config file not found: ${config}"
        return 1
    fi

    # ── Pacman packages ───────────────────────────────────────────────────────
    local -a pacman_pkgs=()
    while IFS= read -r pkg; do
        [[ -n "${pkg}" && ! "${pkg}" =~ ^# ]] && pacman_pkgs+=("${pkg}")
    done < <(yaml_list "${config}" "packages.pacman")

    if [[ ${#pacman_pkgs[@]} -gt 0 ]]; then
        log_step "Installing ${#pacman_pkgs[@]} pacman packages"

        local -a to_install=()
        for pkg in "${pacman_pkgs[@]}"; do
            if is_installed "${pkg}"; then
                log_debug "Already installed: ${pkg}"
            else
                to_install+=("${pkg}")
            fi
        done

        if [[ ${#to_install[@]} -gt 0 ]]; then
            log_info "Packages to install: ${to_install[*]}"
            if run_logged sudo pacman -S --needed --noconfirm "${to_install[@]}"; then
                log_success "Pacman packages installed"
                
                # Enable corepack if nodejs was installed
                if is_installed "nodejs" && command -v corepack &>/dev/null; then
                    log_info "Enabling corepack..."
                    sudo corepack enable 2>/dev/null || log_warn "Could not enable corepack"
                    log_success "Corepack enabled"
                fi
            else
                log_error "Some pacman packages failed to install"
                declare -F record_install_warning &>/dev/null && record_install_warning "Pacman batch install failed (${config##*/})"
            fi
        else
            log_success "All pacman packages already installed"
        fi
    else
        log_warn "No pacman packages found in ${config}"
    fi

    # ── AUR packages ──────────────────────────────────────────────────────────
    local -a aur_pkgs=()
    while IFS= read -r pkg; do
        [[ -n "${pkg}" && ! "${pkg}" =~ ^# ]] && aur_pkgs+=("${pkg}")
    done < <(yaml_list "${config}" "packages.aur")

    if [[ ${#aur_pkgs[@]} -gt 0 ]]; then
        if ! ensure_yay; then
            log_warn "Skipping AUR packages because yay is unavailable"
            declare -F record_install_warning &>/dev/null && record_install_warning "AUR packages skipped (yay unavailable)"
            return 0
        fi
        log_step "Installing ${#aur_pkgs[@]} AUR packages"

        local -a to_install=()
        for pkg in "${aur_pkgs[@]}"; do
            if yay -Q "${pkg}" &>/dev/null; then
                log_debug "Already installed: ${pkg}"
            else
                to_install+=("${pkg}")
            fi
        done

        if [[ ${#to_install[@]} -gt 0 ]]; then
            log_info "Packages to install: ${to_install[*]}"
            if run_logged yay -S --needed --noconfirm --answerdiff None --answerclean None "${to_install[@]}"; then
                log_success "AUR packages installed"
            elif [[ ${#to_install[@]} -gt 1 ]]; then
                # Isolate broken upstream PKGBUILDs so independent AUR packages
                # still get installed instead of aborting as one batch.
                log_warn "Batch AUR install failed; retrying ${#to_install[@]} packages individually..."
                local -a failed_aur=()
                local apkg
                for apkg in "${to_install[@]}"; do
                    if yay -Q "${apkg}" &>/dev/null; then
                        continue
                    fi
                    if run_logged yay -S --needed --noconfirm --answerdiff None --answerclean None "${apkg}"; then
                        log_success "Installed AUR package: ${apkg}"
                    else
                        log_warn "Failed AUR package: ${apkg}"
                        failed_aur+=("${apkg}")
                    fi
                done
                if [[ ${#failed_aur[@]} -gt 0 ]]; then
                    log_warn "Failed AUR packages: ${failed_aur[*]}"
                    declare -F record_install_warning &>/dev/null && record_install_warning "AUR failed: ${failed_aur[*]}"
                else
                    log_success "AUR packages installed via individual fallback"
                fi
            else
                log_warn "Failed AUR package: ${to_install[0]}"
                declare -F record_install_warning &>/dev/null && record_install_warning "AUR failed: ${to_install[0]}"
            fi
        else
            log_success "All AUR packages already installed"
        fi
    fi
}

# /**
#  * install_base_packages()
#  * Convenience function to install core system packages.
#  */
install_base_packages() {
    log_step "Installing base packages"
    install_packages_from_config "${CONFIG_DIR}/base.yaml"
}
