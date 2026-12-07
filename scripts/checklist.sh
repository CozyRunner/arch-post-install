#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Script: checklist.sh
# Description: Pre-flight checklist before running Arch post-installation setup.
#              Can be sourced by install.sh (run_preflight_checklist) or run
#              directly via `./scripts/checklist.sh` / `make checklist`.
# ──────────────────────────────────────────────────────────────────────────────

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    set -euo pipefail
fi

_CHECKLIST_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! declare -f log_info &>/dev/null; then
    # shellcheck source=../modules/core.sh
    source "${_CHECKLIST_ROOT}/modules/core.sh"
fi

# Counters for the active checklist run
CHECKLIST_PASS=0
CHECKLIST_WARN=0
CHECKLIST_FAIL=0

_checklist_emit() {
    local line="$1"
    if [[ -n "${LOG_FILE:-}" && "${CHECKLIST_NO_LOG:-false}" != true ]]; then
        echo -e "${line}" | tee -a "${LOG_FILE}"
    else
        echo -e "${line}"
    fi
}

_checklist_pass() {
    local label="$1"
    local detail="${2:-}"
    CHECKLIST_PASS=$((CHECKLIST_PASS + 1))
    if [[ -n "${detail}" ]]; then
        _checklist_emit "  ${GREEN}[✔]${NC} ${BOLD}${label}${NC} — ${detail}"
    else
        _checklist_emit "  ${GREEN}[✔]${NC} ${BOLD}${label}${NC}"
    fi
}

_checklist_warn() {
    local label="$1"
    local detail="${2:-}"
    CHECKLIST_WARN=$((CHECKLIST_WARN + 1))
    if [[ -n "${detail}" ]]; then
        _checklist_emit "  ${YELLOW}[!]${NC} ${BOLD}${label}${NC} — ${detail}"
    else
        _checklist_emit "  ${YELLOW}[!]${NC} ${BOLD}${label}${NC}"
    fi
}

_checklist_fail() {
    local label="$1"
    local detail="${2:-}"
    CHECKLIST_FAIL=$((CHECKLIST_FAIL + 1))
    if [[ -n "${detail}" ]]; then
        _checklist_emit "  ${RED}[✘]${NC} ${BOLD}${label}${NC} — ${detail}"
    else
        _checklist_emit "  ${RED}[✘]${NC} ${BOLD}${label}${NC}"
    fi
}

_checklist_info() {
    local label="$1"
    local detail="${2:-}"
    _checklist_emit "  ${BLUE}[i]${NC} ${BOLD}${label}${NC} — ${detail}"
}

_checklist_skip() {
    local label="$1"
    local detail="${2:-}"
    _checklist_emit "  ${GRAY}[-]${NC} ${BOLD}${label}${NC} — ${detail}"
}

# Check Arch Linux release marker
_checklist_check_arch() {
    local release_file="${ARCH_RELEASE_FILE:-/etc/arch-release}"
    if [[ -f "${release_file}" ]]; then
        _checklist_pass "Operating system" "Arch Linux detected (${release_file})"
    else
        _checklist_fail "Operating system" "Not running on Arch Linux (missing ${release_file})"
    fi
}

# Check non-root user and sudo/wheel readiness without prompting
_checklist_check_user_sudo() {
    local target_user="${SUDO_USER:-${USER:-$(id -un 2>/dev/null || echo unknown)}}"
    if [[ ${EUID:-1000} -eq 0 ]]; then
        _checklist_fail "User privilege" "Running as root (run as a normal user with sudo)"
        return 0
    fi

    if ! command -v sudo &>/dev/null; then
        _checklist_fail "Sudo access" "'sudo' command not found"
        return 0
    fi

    local user_groups
    user_groups="$(id -Gn 2>/dev/null || true)"
    if sudo -n true 2>/dev/null; then
        _checklist_pass "User & sudo" "User '${target_user}' verified with active sudo access"
    elif [[ " ${user_groups} " == *" wheel "* || " ${user_groups} " == *" sudo "* ]]; then
        _checklist_pass "User & sudo" "Non-root user '${target_user}' in wheel/sudo group"
    else
        _checklist_warn "User & sudo" "User '${target_user}' not in wheel/sudo group (sudo password prompt will verify)"
    fi
}

# Check active internet connection when package operations are required
_checklist_check_network() {
    local mode="$1"
    if [[ "${mode}" == "dotfiles" ]]; then
        _checklist_skip "Internet connection" "Not required for dotfiles mode"
        return 0
    fi
    if [[ "${CHECKLIST_SKIP_NET:-false}" == true ]]; then
        _checklist_skip "Internet connection" "Skipped (CHECKLIST_SKIP_NET=true)"
        return 0
    fi

    if curl -s --max-time 5 https://archlinux.org > /dev/null 2>&1; then
        _checklist_pass "Internet connection" "archlinux.org reachable via HTTPS"
    elif ping -c 1 -W 3 archlinux.org > /dev/null 2>&1; then
        _checklist_pass "Internet connection" "archlinux.org reachable via ICMP"
    else
        _checklist_fail "Internet connection" "Offline — active internet required for '${mode}' mode"
    fi
}

# Check for a stale or active pacman database lock
_checklist_check_pacman_lock() {
    local mode="$1"
    if [[ "${mode}" == "dotfiles" ]]; then
        _checklist_skip "Pacman DB lock" "Not required for dotfiles mode"
        return 0
    fi

    local lock_file="${PACMAN_DB_LOCK:-/var/lib/pacman/db.lck}"
    if [[ -e "${lock_file}" ]]; then
        _checklist_fail "Pacman DB lock" "Lock exists at ${lock_file} (wait for running pacman or remove stale lock)"
    else
        _checklist_pass "Pacman DB lock" "Clear (no active pacman lock)"
    fi
}

# Check free disk space on the target filesystem
_checklist_check_disk() {
    local mode="$1"
    local disk_path="${CHECKLIST_DISK_PATH:-/}"
    local avail_kb avail_mib avail_gib
    avail_kb="$(df -Pk "${disk_path}" 2>/dev/null | awk 'NR>1 && NF>=4 {avail=$(NF-2)} END {print avail}')"

    if [[ -z "${avail_kb}" || ! "${avail_kb}" =~ ^[0-9]+$ ]]; then
        _checklist_warn "Disk space (${disk_path})" "Unable to determine available space"
        return 0
    fi

    avail_mib=$((avail_kb / 1024))
    avail_gib="$(awk -v mib="${avail_mib}" 'BEGIN { printf "%.1f", mib / 1024 }')"

    local min_fail=2048 min_warn=10240
    case "${mode}" in
        base)     min_fail=1024; min_warn=4096 ;;
        dotfiles) min_fail=50;   min_warn=256 ;;
    esac

    if [[ ${avail_mib} -lt ${min_fail} ]]; then
        _checklist_fail "Disk space (${disk_path})" "Only ${avail_gib} GiB free (minimum $((min_fail / 1024)) GiB required for ${mode})"
    elif [[ ${avail_mib} -lt ${min_warn} ]]; then
        _checklist_warn "Disk space (${disk_path})" "${avail_gib} GiB free (recommended >= $((min_warn / 1024)) GiB for ${mode})"
    else
        _checklist_pass "Disk space (${disk_path})" "${avail_gib} GiB available"
    fi
}

# Check prerequisite CLI tools
_checklist_check_tools() {
    local mode="$1"

    if command -v yq &>/dev/null; then
        _checklist_pass "YAML parser (yq)" "Installed"
    elif [[ "${mode}" == "dotfiles" ]]; then
        _checklist_fail "YAML parser (yq)" "Missing — required for dotfiles mode (sudo pacman -S --needed yq)"
    else
        _checklist_warn "YAML parser (yq)" "Not installed yet (installer installs yq during system update)"
    fi

    local -a missing_tools=()
    local cmd
    for cmd in git curl jq; do
        if ! command -v "${cmd}" &>/dev/null; then
            missing_tools+=("${cmd}")
        fi
    done

    if [[ ${#missing_tools[@]} -eq 0 ]]; then
        _checklist_pass "Core CLI utilities" "git, curl, jq present"
    else
        _checklist_warn "Core CLI utilities" "Missing: ${missing_tools[*]} (sudo pacman -S --needed ${missing_tools[*]})"
    fi
}

# Inspect root filesystem (Btrfs snapshots) and GPU hardware
_checklist_check_hardware() {
    local mode="$1"
    local root_fstype="${CHECKLIST_ROOT_FSTYPE:-$(findmnt -n -o FSTYPE / 2>/dev/null || echo unknown)}"

    if [[ "${mode}" == "dotfiles" ]]; then
        _checklist_skip "Root filesystem" "Not modified in dotfiles mode (${root_fstype})"
    elif [[ "${root_fstype}" == "btrfs" ]]; then
        _checklist_pass "Root filesystem" "Btrfs detected (Snapper snapshots will be configured)"
    else
        _checklist_info "Root filesystem" "Detected '${root_fstype}' (Btrfs Snapper setup will be skipped)"
    fi

    if [[ "${mode}" == "full" ]]; then
        if command -v lspci &>/dev/null; then
            local gpu_info
            gpu_info="$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | head -n 2 | sed 's/^[^:]*: //' | paste -sd '; ' - || true)"
            if [[ -n "${gpu_info}" ]]; then
                _checklist_info "Graphics adapter" "${gpu_info}"
                if [[ "${gpu_info,,}" == *"nvidia"* ]]; then
                    _checklist_warn "GPU driver check" "NVIDIA detected — config/hyprland.yaml includes vulkan-radeon (review GPU packages before full install)"
                fi
            fi
        fi

        local dm_session="${XDG_SESSION_TYPE:-tty}"
        _checklist_info "Current session" "${dm_session} (DISPLAY=${DISPLAY:-none}, WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-none})"
    fi
}

# Count existing vs symlinked vs fresh dotfile targets without modifying anything
_checklist_inspect_dotfiles() {
    local prof_cfg="$1"
    local new_count=0 linked_count=0 backup_count=0 missing_src=0
    local entry

    while IFS= read -r entry; do
        [[ -z "${entry}" ]] && continue
        local src="${DOTFILES_DIR}/${entry}"
        local dest="${HOME}/.config/${entry}"

        if [[ ! -d "${src}" ]]; then
            missing_src=$((missing_src + 1))
        elif [[ -L "${dest}" ]]; then
            linked_count=$((linked_count + 1))
        elif [[ -e "${dest}" ]]; then
            backup_count=$((backup_count + 1))
        else
            new_count=$((new_count + 1))
        fi
    done < <(yaml_list "${prof_cfg}" "dotfiles")

    if [[ ${backup_count} -gt 0 ]]; then
        _checklist_warn "Dotfiles impact" "${new_count} new, ${linked_count} re-linked, ${backup_count} existing ~/.config entries will move to ~/.config-backup-*/"
    else
        _checklist_pass "Dotfiles impact" "${new_count} new, ${linked_count} already linked, 0 backups needed"
    fi

    if [[ ${missing_src} -gt 0 ]]; then
        _checklist_warn "Dotfiles sources" "${missing_src} declared entries missing under ${DOTFILES_DIR}/ (will be skipped)"
    fi
}

# Validate required YAML files and summarize target configuration
_checklist_check_configs() {
    local mode="$1"
    local profile="$2"
    local base_cfg="${CONFIG_DIR}/base.yaml"
    local prof_cfg="${CONFIG_DIR}/${profile}.yaml"

    if [[ "${mode}" != "dotfiles" ]]; then
        if [[ ! -f "${base_cfg}" ]]; then
            _checklist_fail "Base configuration" "Missing ${base_cfg}"
        elif command -v yq &>/dev/null && ! yq '.' "${base_cfg}" >/dev/null 2>&1; then
            _checklist_fail "Base configuration" "Invalid YAML syntax in ${base_cfg}"
        else
            _checklist_pass "Base configuration" "Found ${base_cfg}"
        fi
    fi

    if [[ "${mode}" != "base" ]]; then
        if [[ ! -f "${prof_cfg}" ]]; then
            _checklist_fail "Profile configuration" "Missing ${prof_cfg}"
        elif command -v yq &>/dev/null && ! yq '.' "${prof_cfg}" >/dev/null 2>&1; then
            _checklist_fail "Profile configuration" "Invalid YAML syntax in ${prof_cfg}"
        else
            _checklist_pass "Profile configuration" "Found ${prof_cfg}"
        fi
    fi

    if ! command -v yq &>/dev/null; then
        _checklist_info "YAML summary" "Deferred until yq is installed"
        return 0
    fi

    if [[ "${mode}" != "dotfiles" && -f "${base_cfg}" ]]; then
        local host tz loc key shell_val groups_val pac_cnt aur_cnt flat_cnt svc_cnt
        host="$(yaml_value "${base_cfg}" "system.hostname" 2>/dev/null || echo "")"
        tz="$(yaml_value "${base_cfg}" "system.timezone" 2>/dev/null || echo "")"
        loc="$(yaml_value "${base_cfg}" "system.locale" 2>/dev/null || echo "")"
        key="$(yaml_value "${base_cfg}" "system.keymap" 2>/dev/null || echo "")"
        shell_val="$(yaml_value "${base_cfg}" "user.shell" 2>/dev/null || echo "")"
        groups_val="$(yaml_list "${base_cfg}" "user.groups" 2>/dev/null | paste -sd ',' - || true)"
        pac_cnt="$(yaml_list "${base_cfg}" "packages.pacman" 2>/dev/null | wc -l | tr -d ' ')"
        aur_cnt="$(yaml_list "${base_cfg}" "packages.aur" 2>/dev/null | wc -l | tr -d ' ')"
        flat_cnt="$(yaml_list "${base_cfg}" "packages.flatpak" 2>/dev/null | wc -l | tr -d ' ')"
        svc_cnt="$(yaml_list "${base_cfg}" "services" 2>/dev/null | wc -l | tr -d ' ')"

        _checklist_info "System target" "hostname=${host:-unset}, timezone=${tz:-unset}, locale=${loc:-unset}, keymap=${key:-unset}"
        _checklist_info "User target" "shell=${shell_val:-unset}, groups=[${groups_val:-none}]"
        _checklist_info "Base workload" "${pac_cnt} pacman, ${aur_cnt} AUR, ${flat_cnt} flatpak, ${svc_cnt} services + UFW (SSH preserved)"
    fi

    if [[ "${mode}" != "base" && -f "${prof_cfg}" ]]; then
        if [[ "${mode}" == "full" ]]; then
            local dm p_pac p_aur p_flat p_svc
            dm="$(yaml_value "${prof_cfg}" "display_manager" 2>/dev/null || echo "none")"
            p_pac="$(yaml_list "${prof_cfg}" "packages.pacman" 2>/dev/null | wc -l | tr -d ' ')"
            p_aur="$(yaml_list "${prof_cfg}" "packages.aur" 2>/dev/null | wc -l | tr -d ' ')"
            p_flat="$(yaml_list "${prof_cfg}" "packages.flatpak" 2>/dev/null | wc -l | tr -d ' ')"
            p_svc="$(yaml_list "${prof_cfg}" "services" 2>/dev/null | wc -l | tr -d ' ')"
            _checklist_info "Profile (${profile})" "display_manager=${dm:-none}, ${p_pac} pacman, ${p_aur} AUR, ${p_flat} flatpak, ${p_svc} services"
        fi
        _checklist_inspect_dotfiles "${prof_cfg}"
    fi
}

# /**
#  * run_preflight_checklist()
#  * Evaluates environment, hardware, and config pre-flight items for a mode
#  * and profile. Returns 0 when no blockers are found, 1 if any [FAIL] occurred.
#  *
#  * @param {string} mode     full | base | dotfiles
#  * @param {string} profile  Target profile name (default: hyprland)
#  */
run_preflight_checklist() {
    local mode="${1:-full}"
    local profile="${2:-hyprland}"

    CHECKLIST_PASS=0
    CHECKLIST_WARN=0
    CHECKLIST_FAIL=0

    _checklist_emit ""
    _checklist_emit "${CYAN}${BOLD}━━ Pre-Flight Checklist (${mode} / profile: ${profile}) ━━${NC}"
    _checklist_emit ""
    _checklist_emit "  ${BOLD}System & Prerequisites:${NC}"
    _checklist_check_arch
    _checklist_check_user_sudo
    _checklist_check_network "${mode}"
    _checklist_check_pacman_lock "${mode}"
    _checklist_check_disk "${mode}"
    _checklist_check_tools "${mode}"

    _checklist_emit ""
    _checklist_emit "  ${BOLD}Hardware & Environment:${NC}"
    _checklist_check_hardware "${mode}"

    _checklist_emit ""
    _checklist_emit "  ${BOLD}Configuration & Impact Review:${NC}"
    _checklist_check_configs "${mode}" "${profile}"

    _checklist_emit ""
    _checklist_emit "  ${BOLD}Checklist Summary:${NC} ${GREEN}${CHECKLIST_PASS} passed${NC}, ${YELLOW}${CHECKLIST_WARN} warnings${NC}, ${RED}${CHECKLIST_FAIL} blockers${NC}"
    _checklist_emit ""

    if [[ ${CHECKLIST_FAIL} -gt 0 ]]; then
        log_error "Pre-flight checklist failed with ${CHECKLIST_FAIL} blocker(s). Resolve them before proceeding."
        return 1
    fi

    return 0
}

_checklist_usage() {
    cat << EOF
Usage: ./scripts/checklist.sh [OPTIONS]

Run the read-only pre-flight checklist before executing post-install setup.

Options:
  -m, --mode MODE      Install mode to validate: full | base | dotfiles (default: full)
  -p, --profile NAME   Target desktop profile (default: hyprland)
  -h, --help           Show this help message
EOF
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    _mode="full"
    _profile="hyprland"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -m|--mode)
                if [[ -z "${2:-}" || ! "$2" =~ ^(full|base|dotfiles)$ ]]; then
                    echo "Error: --mode must be one of: full, base, dotfiles" >&2
                    exit 3
                fi
                _mode="$2"
                shift 2
                ;;
            -p|--profile)
                if [[ -z "${2:-}" ]]; then
                    echo "Error: --profile requires a name argument" >&2
                    exit 3
                fi
                _profile="$2"
                shift 2
                ;;
            -h|--help)
                _checklist_usage
                exit 0
                ;;
            full|base|dotfiles)
                _mode="$1"
                shift
                ;;
            *)
                echo "Unknown option: $1" >&2
                _checklist_usage >&2
                exit 3
                ;;
        esac
    done

    CHECKLIST_NO_LOG=true
    run_preflight_checklist "${_mode}" "${_profile}"
fi
