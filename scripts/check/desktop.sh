#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Check Category: desktop.sh
# Description: Validates graphical desktop environment, Hyprland configuration,
#              portals, and desktop ecosystem components.
# ──────────────────────────────────────────────────────────────────────────────

# shellcheck disable=SC2154,SC1091,SC2034

check_desktop() {
    print_category_header "Desktop Environment & Hyprland Configuration"

    local profile_name="${PROFILE:-${DEFAULT_PROFILE}}"
    local profile_yaml="${CUSTOM_CONFIG:-${CONFIG_DIR}/${profile_name}.yaml}"

    if [[ ! -f "${profile_yaml}" ]]; then
        skip "desktop" "desktop_profile" "No desktop profile configured (${profile_name}.yaml not found)"
        return 0
    fi

    # 1. Compositor binary
    if package_installed "hyprland" || command_exists Hyprland || command_exists hyprland; then
        pass "desktop" "compositor" "Hyprland compositor is installed"
    else
        warn "desktop" "compositor" "Hyprland compositor is not installed" \
             "Install Hyprland: sudo pacman -S hyprland" \
             "sudo pacman -S hyprland"
    fi

    # 2. Hyprland configuration file
    local hypr_cfg="${HOME}/.config/hypr/hyprland.lua"
    local hypr_cfg_legacy="${HOME}/.config/hypr/hyprland.conf"

    if [[ -f "${hypr_cfg}" ]]; then
        pass "desktop" "hyprland_config" "Hyprland Lua config present (~/.config/hypr/hyprland.lua)"
    elif [[ -f "${hypr_cfg_legacy}" ]]; then
        pass "desktop" "hyprland_config" "Hyprland conf present (~/.config/hypr/hyprland.conf)"
    else
        warn "desktop" "hyprland_config" "No Hyprland configuration found in ~/.config/hypr/" \
             "Deploy dotfiles from repository root" \
             "./install.sh -p ${profile_name} dotfiles"
    fi

    # 3. Essential desktop ecosystem tools
    local -a de_tools=("waybar" "rofi" "kitty" "xdg-desktop-portal-hyprland")
    for tool in "${de_tools[@]}"; do
        if package_installed "${tool}" || command_exists "${tool}"; then
            pass "desktop" "tool_${tool}" "Desktop component '${tool}' is installed"
        else
            warn "desktop" "tool_${tool}" "Desktop component '${tool}' is missing" \
                 "" "sudo pacman -S --needed ${tool}"
        fi
    done

    # Notification daemon: accept either swaync (primary) or dunst
    if package_installed "swaync" || command_exists swaync; then
        pass "desktop" "tool_notifications" "Notification daemon 'swaync' is installed"
    elif package_installed "dunst" || command_exists dunst; then
        pass "desktop" "tool_notifications" "Notification daemon 'dunst' is installed"
    else
        warn "desktop" "tool_notifications" "No notification daemon installed (swaync/dunst)" \
             "Install notification daemon" "sudo pacman -S --needed swaync" \
             "swaync or dunst installed" "missing"
    fi

    # GTK portal backend (used for file pickers and wallpaper portal requests)
    if package_installed "xdg-desktop-portal-gtk"; then
        pass "desktop" "tool_portal_gtk" "GTK desktop portal backend is installed"
    else
        info "desktop" "tool_portal_gtk" "Optional package 'xdg-desktop-portal-gtk' not installed"
    fi

    # Optional display manager configured in profile
    local target_dm
    target_dm="$(yaml_value_get "${profile_yaml}" "display_manager")"
    case "${target_dm}" in
        sddm|greetd)
            if service_enabled "${target_dm}.service" || service_enabled "${target_dm}"; then
                pass "desktop" "display_manager" "Display manager '${target_dm}' is enabled"
            else
                warn "desktop" "display_manager" "Display manager '${target_dm}' is not enabled" \
                     "Enable display manager service" "sudo systemctl enable ${target_dm}.service" \
                     "enabled" "disabled"
            fi
            ;;
    esac

    # 4. Dotfiles symlinks
    local -a dotfiles_list=()
    while IFS= read -r df; do
        [[ -n "${df}" && ! "${df}" =~ ^# ]] && dotfiles_list+=("${df}")
    done < <(yaml_list_get "${profile_yaml}" "dotfiles")

    for df in "${dotfiles_list[@]}"; do
        local target="${HOME}/.config/${df}"
        local expected_src="${DOTFILES_DIR}/${df}"
        if [[ -L "${target}" && ! -e "${target}" ]]; then
            warn "desktop" "dotfile_${df}" "Config symlink ~/.config/${df} is broken" \
                 "Target points to nonexistent path; re-deploy dotfiles" "./install.sh -p ${profile_name} dotfiles" \
                 "valid symlink -> ${expected_src}" "broken symlink"
        elif [[ -L "${target}" ]]; then
            local actual_src=""
            actual_src="$(readlink -f "${target}" 2>/dev/null || readlink "${target}" 2>/dev/null || true)"
            local resolved_exp=""
            resolved_exp="$(readlink -f "${expected_src}" 2>/dev/null || printf '%s' "${expected_src}")"
            if [[ "${actual_src}" == "${resolved_exp}" ]]; then
                pass "desktop" "dotfile_${df}" "Config symlink ~/.config/${df} -> ${expected_src}"
            else
                warn "desktop" "dotfile_${df}" "Config symlink ~/.config/${df} points to unexpected target" \
                     "Points to '${actual_src}' instead of '${resolved_exp}'" "./install.sh -p ${profile_name} dotfiles" \
                     "${resolved_exp}" "${actual_src}"
            fi
        elif [[ -d "${target}" ]]; then
            pass "desktop" "dotfile_${df}" "Config directory ~/.config/${df} exists (non-symlink)"
        else
            warn "desktop" "dotfile_${df}" "Config ~/.config/${df} not deployed" \
                 "Deploy dotfiles from repository root" "./install.sh -p ${profile_name} dotfiles"
        fi
    done
}

health_desktop() {
    print_category_header "Desktop Session Runtime Health"

    # 1. Active graphical session
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        pass "desktop" "session_type" "Active Wayland session: ${WAYLAND_DISPLAY}"
    elif [[ -n "${DISPLAY:-}" ]]; then
        pass "desktop" "session_type" "Active X11 session: ${DISPLAY}"
    else
        info "desktop" "session_type" "No active graphical session detected (running in TTY/SSH or non-interactive mode)"
    fi

    # 2. XDG Desktop Portal health
    if user_service_active "xdg-desktop-portal"; then
        pass "desktop" "portal_service" "XDG desktop portal user service is active"
    elif [[ -n "${WAYLAND_DISPLAY:-}" || -n "${DISPLAY:-}" ]]; then
        warn "desktop" "portal_service" "XDG desktop portal user service is inactive"
    fi
}
