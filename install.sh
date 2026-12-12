#!/usr/bin/env bash

# ─────────────────────────────────────────────
# Arch Linux Post-Installation Script
# Entry point — Hyprland desktop setup
# ─────────────────────────────────────────────

set -euo pipefail

# Resolve project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Load all modules
source "${SCRIPT_DIR}/modules/core.sh"
source "${SCRIPT_DIR}/modules/packages.sh"
source "${SCRIPT_DIR}/modules/services.sh"
source "${SCRIPT_DIR}/modules/users.sh"
source "${SCRIPT_DIR}/modules/dotfiles.sh"
source "${SCRIPT_DIR}/modules/system.sh"
source "${SCRIPT_DIR}/modules/btrfs.sh"
source "${SCRIPT_DIR}/modules/flatpak.sh"
source "${SCRIPT_DIR}/scripts/checklist.sh"

# Load profiles (plugin-based)
if [[ -d "${SCRIPT_DIR}/profiles" ]]; then
    for profile in "${SCRIPT_DIR}/profiles/"*.sh; do
        # shellcheck disable=SC1090
        [[ -f "${profile}" ]] && source "${profile}"
    done
fi

# Global profile/confirmation defaults
AUTO_YES="${AUTO_YES:-false}"
PROFILE="${PROFILE:-hyprland}"
PROFILE_EXPLICIT=false
SKIP_CHECKLIST="${SKIP_CHECKLIST:-false}"

# ── Help ──────────────────────────────────────
show_help() {
    cat << EOF
Usage: ./install.sh [OPTIONS] [MODE]

Modes:
  full        Full install (Base + Hyprland + dotfiles + optimizations)
  base        Base system only (no DE)
  dotfiles    Deploy dotfiles only

Options:
  -p, --profile NAME  Target desktop profile (default: hyprland)
  -y, --yes           Non-interactive mode (skip confirmation prompt)
  --skip-update       Run pacman -Sy without full -Syu system upgrade
  --skip-checklist    Skip interactive pre-flight checklist output
  -v, --verbose       Enable verbose output
  -d, --dry-run       Show what would be done without executing
  -h, --help          Show this help message

Examples:
  ./install.sh              Interactive mode
  ./install.sh full         Full install non-interactively
  ./install.sh -y full      Unattended full install
  ./install.sh -v base      Verbose base install
  ./install.sh -d dotfiles  Preview dotfiles deployment
EOF
}

# ── Parse Arguments ────────────────────────────
while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--verbose)
            # shellcheck disable=SC2034
            VERBOSE=true
            shift
            ;;
        -d|--dry-run)
            DRY_RUN=true
            shift
            ;;
        -y|--yes)
            AUTO_YES=true
            shift
            ;;
        --skip-update)
            # shellcheck disable=SC2034
            SKIP_UPDATE=true
            shift
            ;;
        --skip-checklist)
            SKIP_CHECKLIST=true
            shift
            ;;
        -p|--profile)
            if [[ -z "${2:-}" ]]; then
                echo "Error: --profile requires a name argument" >&2
                exit 3
            fi
            PROFILE="$2"
            PROFILE_EXPLICIT=true
            shift 2
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        full|base|dotfiles)
            MODE="$1"
            shift
            ;;
        *)
            echo "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# ── Banner ────────────────────────────────────
show_banner() {
    echo -e "${CYAN}${BOLD}"
    echo "  ╔══════════════════════════════════════╗"
    echo "  ║    Arch Linux Post-Install Script    ║"
    echo "  ║         Hyprland Edition             ║"
    echo "  ╚══════════════════════════════════════╝"
    echo -e "${NC}"
    echo -e "  ${BLUE}Log file:${NC} ${LOG_FILE}"
    echo ""
}

# ── Mode Selection ────────────────────────────
select_mode() {
    echo -e "${BOLD}What would you like to install?${NC}"
    echo ""
    echo -e "  ${CYAN}1)${NC} Full install    — Base + Hyprland + dotfiles"
    echo -e "  ${CYAN}2)${NC} Base only       — Packages & system config, no DE"
    echo -e "  ${CYAN}3)${NC} Dotfiles only   — Deploy configs to ~/.config/"
    echo -e "  ${CYAN}0)${NC} Exit"
    echo ""
    read -rp "  Choice [1-3]: " choice
    echo ""

    case "${choice}" in
        1) MODE="full" ;;
        2) MODE="base" ;;
        3) MODE="dotfiles" ;;
        0) echo "Bye!"; exit 0 ;;
        *) log_error "Invalid choice."; exit 1 ;;
    esac
}

# ── Confirmation ──────────────────────────────
confirm_install() {
    echo -e "${YELLOW}${BOLD}Install mode: ${MODE}${NC}"
    echo -e "This will:"

    case "${MODE}" in
        full)
            echo -e "  • Optimize pacman (parallel downloads, color) and Reflector mirrors"
            echo -e "  • Update the system (pacman -Syu)"
            echo -e "  • Install base + Hyprland packages (pacman + AUR via yay)"
            echo -e "  • Configure ZRAM swap, Bluetooth AutoEnable, and UFW firewall (preserving SSH)"
            echo -e "  • Configure Btrfs Snapper automated snapshots (if Btrfs)"
            echo -e "  • Enable base and profile system/user services"
            echo -e "  • Configure user account, shell, and groups (wheel, docker)"
            echo -e "  • Deploy dotfiles (symlinked to ~/.config/)"
            ;;
        base)
            echo -e "  • Optimize pacman (parallel downloads, color) and Reflector mirrors"
            echo -e "  • Update the system (pacman -Syu)"
            echo -e "  • Install base packages"
            echo -e "  • Configure ZRAM swap and UFW firewall (preserving SSH)"
            echo -e "  • Configure Btrfs Snapper automated snapshots (if Btrfs)"
            echo -e "  • Enable base services (including sshd, NetworkManager, docker)"
            echo -e "  • Configure user account, shell, and groups (wheel, docker)"
            ;;
        dotfiles)
            echo -e "  • Deploy Hyprland dotfiles (symlinked to ~/.config/)"
            ;;
    esac

    if [[ "${AUTO_YES}" == true ]]; then
        log_info "Auto-confirmed installation mode: ${MODE} (--yes)"
        return 0
    fi

    echo ""
    while true; do
        read -rp "  Proceed? [y/N/p] (y=yes, p=preview plan, N=abort): " yn
        case "${yn}" in
            [Yy]*) break ;;
            [Pp]*)
                echo ""
                show_execution_plan || true
                echo ""
                ;;
            *) echo "Aborted."; exit 0 ;;
        esac
    done
}

# ── Dry-run: delegate to the planner ───────────
# The previous implementation printed the 14 function names it *would* call
# without performing any state discovery, and it disagreed with the planner
# (e.g. it implied dotfile backups that deploy_dotfiles_from_config never
# performed). `arch-postinstall plan` is the real desired-vs-current
# implementation, so it is now the single source of truth for previews.
# This also means a dry run needs no sudo and makes no changes at all.
show_execution_plan() {
    local planner="${SCRIPT_DIR}/bin/arch-postinstall"

    if [[ ! -x "${planner}" ]]; then
        log_error "Planner not found at ${planner}"
        return 4
    fi

    log_warn "DRY RUN MODE — no changes will be made"
    log_info "Delegating to the planner for real desired-vs-current state"
    echo ""

    if [[ "${MODE}" == "dotfiles" ]]; then
        "${planner}" plan --profile "${PROFILE}" --config "${CONFIG_DIR}/${PROFILE}.yaml"
    else
        "${planner}" plan --profile "${PROFILE}"
    fi
}

# ── Validate Target Profile ──────────────────
validate_profile() {
    # `base` mode does not use a desktop profile unless -p/--profile was given.
    if [[ "${MODE:-}" == "base" && "${PROFILE_EXPLICIT}" != true ]]; then
        return 0
    fi

    if [[ ! -f "${CONFIG_DIR}/${PROFILE}.yaml" ]] && ! declare -f "setup_${PROFILE}" &>/dev/null; then
        log_error "Unknown profile '${PROFILE}': neither ${CONFIG_DIR}/${PROFILE}.yaml nor setup_${PROFILE}() exists."
        exit 3
    fi
}

# ── Main ──────────────────────────────────────
main() {
    show_banner

    # Validate explicit profile before environment checks so typos fail fast
    if [[ "${PROFILE_EXPLICIT}" == true ]]; then
        validate_profile
    fi

    # Pre-flight checks
    require_arch

    # Mode selection (can be overridden via CLI arg)
    if [[ -z "${MODE:-}" ]]; then
        select_mode
    fi
    validate_profile

    # Dry-run short-circuits before any privileged or mutating step.
    if [[ "${DRY_RUN}" == true ]]; then
        show_execution_plan
        exit $?
    fi

    if [[ "${SKIP_CHECKLIST}" != true ]]; then
        if ! run_preflight_checklist "${MODE}" "${PROFILE}"; then
            exit 1
        fi
    else
        log_warn "Pre-flight checklist skipped (--skip-checklist)"
    fi

    confirm_install
    require_root
    start_sudo_keepalive

    log_step "Starting '${MODE}' installation (profile: ${PROFILE})"

    case "${MODE}" in
        full)
            tune_pacman
            tune_reflector
            apply_system_updates
            # setup_core() installs yq; verify before the first config read.
            require_yaml_parser || exit 4
            install_base_packages
            enable_base_services
            setup_users
            setup_zram
            setup_firewall
            setup_btrfs_snapshots
            tune_bluetooth
            ensure_yay || log_warn "yay bootstrap failed — AUR packages may be skipped"
            setup_system_fonts
            setup_flatpak
            if declare -f "setup_${PROFILE}" &>/dev/null; then
                "setup_${PROFILE}"
            else
                log_warn "No setup_${PROFILE}() handler defined; deploying ${PROFILE}.yaml directly"
                local p_cfg="${CONFIG_DIR}/${PROFILE}.yaml"
                if [[ -f "${p_cfg}" ]]; then
                    install_packages_from_config "${p_cfg}"
                    enable_services_from_config "${p_cfg}"
                    deploy_dotfiles_from_config "${p_cfg}"
                fi
            fi
            # Configure Fish/Fisher AFTER profile dotfiles are symlinked so
            # ~/.config/fish is already linked and never triggers a bogus backup.
            setup_system_shell
            ;;
        base)
            tune_pacman
            tune_reflector
            apply_system_updates
            # setup_core() installs yq; verify before the first config read.
            require_yaml_parser || exit 4
            install_base_packages
            enable_base_services
            setup_users
            setup_zram
            setup_firewall
            setup_btrfs_snapshots
            setup_system_fonts
            setup_system_shell
            ;;
        dotfiles)
            # This mode skips setup_core, so yq may not be installed yet.
            require_yaml_parser || exit 4
            deploy_dotfiles_from_config "${CONFIG_DIR}/${PROFILE}.yaml"
            ;;
        *)
            log_error "Unknown mode: ${MODE}"
            echo "Usage: ./install.sh [full|base|dotfiles]"
            exit 1
            ;;
    esac

    # Done
    echo ""
    if [[ ${#INSTALL_WARNINGS[@]} -gt 0 ]]; then
        log_step "Installation finished with ${#INSTALL_WARNINGS[@]} warning(s)"
        local w
        for w in "${INSTALL_WARNINGS[@]}"; do
            echo -e "  ${YELLOW}[!]${NC} ${w}"
        done
        echo ""
        echo -e "  ${YELLOW}Review the log and run:${NC} ${BOLD}./bin/arch-postinstall doctor${NC}"
    else
        log_step "Installation complete!"
    fi
    echo -e "  ${GREEN}${BOLD}✔ Mode:${NC}  ${MODE}"
    echo -e "  ${GREEN}${BOLD}✔ Log:${NC}   ${LOG_FILE}"
    echo ""
    if [[ -x "${SCRIPT_DIR}/bin/arch-postinstall" ]]; then
        echo -e "  ${CYAN}${BOLD}System Validation & Health:${NC}"
        echo -e "    Validate setup:    ${BOLD}./bin/arch-postinstall check${NC}"
        echo -e "    System health:     ${BOLD}./bin/arch-postinstall health${NC}"
        echo -e "    Diagnose issues:   ${BOLD}./bin/arch-postinstall doctor${NC}"
        echo -e "    Apply fixes:       ${BOLD}./bin/arch-postinstall doctor --fix${NC}"
        echo ""
    fi
    echo -e "  ${YELLOW}Reboot recommended:${NC} ${BOLD}sudo reboot${NC}"
    echo ""
}

main "$@"
