#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Module: core.sh
# Description: Shared utilities, logging engine, and YAML parsing fallbacks.
#              This is the heart of the post-install framework.
# ──────────────────────────────────────────────────────────────────────────────

# Resolve the root directory of the project
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC2034
CONFIG_DIR="${SCRIPT_DIR}/config"
# shellcheck disable=SC2034
DOTFILES_DIR="${SCRIPT_DIR}/dotfiles"
LOG_DIR="${SCRIPT_DIR}/logs"

# Ensure log directory exists
mkdir -p "${LOG_DIR}"

# Log file for current run
LOG_FILE="${LOG_DIR}/install-$(date +%Y%m%d-%H%M%S).log"

# Global flags
# shellcheck disable=SC2034
VERBOSE=false
# shellcheck disable=SC2034
DRY_RUN=false
# shellcheck disable=SC2034
SKIP_UPDATE=false

# Accumulated non-fatal warnings across modules so partial failures are
# surfaced at the end of install.sh instead of being buried in scrollback.
declare -a INSTALL_WARNINGS=()
_SUDO_KEEPALIVE_PID=""

record_install_warning() {
    local msg="$1"
    INSTALL_WARNINGS+=("${msg}")
}

start_sudo_keepalive() {
    if [[ -n "${_SUDO_KEEPALIVE_PID}" ]] && kill -0 "${_SUDO_KEEPALIVE_PID}" 2>/dev/null; then
        return 0
    fi
    # Refresh cached sudo credentials every 50s while parent PID is still alive.
    (
        local parent_pid="$$"
        while kill -0 "${parent_pid}" 2>/dev/null; do
            sudo -n true 2>/dev/null || exit 0
            sleep 50 || exit 0
        done
    ) >/dev/null 2>&1 &
    _SUDO_KEEPALIVE_PID=$!
}

stop_sudo_keepalive() {
    if [[ -n "${_SUDO_KEEPALIVE_PID}" ]]; then
        kill "${_SUDO_KEEPALIVE_PID}" 2>/dev/null || true
        wait "${_SUDO_KEEPALIVE_PID}" 2>/dev/null || true
        _SUDO_KEEPALIVE_PID=""
    fi
}

# /**
#  * cleanup_on_exit()
#  * Handles script termination, stops sudo keepalive, and logs errors if non-zero.
#  */
cleanup_on_exit() {
    local exit_code=$?
    stop_sudo_keepalive
    if [[ ${exit_code} -ne 0 ]]; then
        log_error "Script failed (exit ${exit_code}). Log saved to: ${LOG_FILE}"
    fi
}
trap cleanup_on_exit EXIT

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
GRAY='\033[0;90m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# ── Logging ───────────────────────────────────────────────────────────────────
# Standardized logging functions that print to stdout and append to the log file.

log_info()    { echo -e "${BLUE}[INFO]${NC}    $*" | tee -a "${LOG_FILE}"; }
log_success() { echo -e "${GREEN}[OK]${NC}      $*" | tee -a "${LOG_FILE}"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC}    $*" | tee -a "${LOG_FILE}"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $*" | tee -a "${LOG_FILE}"; }
log_step()    { echo -e "\n${CYAN}${BOLD}▸ $*${NC}\n" | tee -a "${LOG_FILE}"; }
log_debug()   { [[ "${VERBOSE}" == true ]] && echo -e "${GRAY}[DEBUG]${NC}  $*" | tee -a "${LOG_FILE}" || true; }

# /**
#  * run_logged()
#  * Runs a command, appends its combined output to the log, prints it, and
#  * returns the COMMAND's exit status.
#  *
#  * Prefer this over `if some_cmd | tee -a "$LOG_FILE"; then`:
#  * without `set -o pipefail` a pipeline's status is tee's status, so a failed
#  * command reads as success. The Makefile targets source core.sh directly and
#  * do NOT set pipefail, so that pattern silently inverts these decisions.
#  */
run_logged() {
    local rc=0
    local errexit_was=0
    [[ $- == *e* ]] && errexit_was=1

    # Stream output live via PIPESTATUS[0] without buffering long pacman/AUR
    # builds in memory, while staying independent of caller pipefail settings.
    set +e
    if [[ -n "${LOG_FILE:-}" ]]; then
        "$@" 2>&1 | tee -a "${LOG_FILE}"
        rc="${PIPESTATUS[0]}"
    else
        "$@" 2>&1
        rc=$?
    fi
    [[ ${errexit_was} -eq 1 ]] && set -e
    return "${rc}"
}

# /**
#  * set_etc_key()
#  * Sets a single KEY=value entry in a shell-style /etc configuration file,
#  * preserving every other key and the file's comments.
#  *
#  * `echo "KEY=value" | sudo tee /etc/file` replaces the ENTIRE file. For
#  * /etc/locale.conf that destroyed any LC_* the user had set (LC_TIME,
#  * LC_COLLATE, …); for /etc/vconsole.conf it destroyed FONT. This rewrites
#  * only the named key: an existing assignment is replaced in place, a new one
#  * is appended.
#  *
#  * @param {string} key     Key to set (e.g. LANG)
#  * @param {string} value   Value to assign
#  * @param {string} file    Target file
#  */
set_etc_key() {
    local key="$1"
    local value="$2"
    local file="$3"

    # Reject a value that could inject a second entry via a newline.
    if [[ "${key}" == *$'\n'* || "${value}" == *$'\n'* ]]; then
        log_error "Refusing multi-line value for ${key} in ${file}"
        return 1
    fi

    # awk reads the file, replaces the matching key in place, passes every
    # other line through verbatim (comments and all), and appends the key if
    # it was absent. `NR==FNR` distinguishes an existing file from stdin.
    printf '%s\n' "${key}=${value}" \
        | sudo awk -v key="${key}" -v repl="${key}=${value}" '
            NR==FNR {
                if ($0 ~ "^[[:space:]]*" key "=") { print repl; seen=1 }
                else { print }
                next
            }
            { if (!seen) { print repl; seen=1 } }
        ' "${file}" - | sudo tee "${file}.set_etc_key.tmp" > /dev/null \
        || { log_error "Failed to update ${key} in ${file}"; return 1; }
    sudo mv "${file}.set_etc_key.tmp" "${file}"
}

# ── Network check ─────────────────────────────────────────────────────────────
# /**
#  * check_internet()
#  * Verifies that the system has an active internet connection.
#  * Returns 0 if connected, 1 otherwise.
#  */
check_internet() {
    log_step "Checking internet connectivity..."
    if curl -s --max-time 5 https://archlinux.org > /dev/null 2>&1; then
        log_success "Internet connection verified"
        return 0
    elif ping -c 1 -W 3 archlinux.org > /dev/null 2>&1; then
        log_success "Internet connection verified (via ping)"
        return 0
    else
        log_error "No internet connection. Please check your network."
        return 1
    fi
}

# ── Checks ────────────────────────────────────────────────────────────────────
# /**
#  * require_root()
#  * Ensures the script is NOT run as root, but that the user has sudo privileges.
#  */
require_root() {
    if [[ $EUID -eq 0 ]]; then
        log_error "Do not run this script as root. Use a normal user with sudo."
        exit 1
    fi

    # Verify sudo access
    if ! sudo -v 2>/dev/null; then
        log_error "sudo access required but not available. Add user to wheel group."
        exit 1
    fi
}

# /**
#  * require_arch()
#  * Ensures the script is running on Arch Linux.
#  */
require_arch() {
    if [[ ! -f /etc/arch-release ]]; then
        log_error "This script is designed for Arch Linux only."
        exit 1
    fi
}

# /**
#  * require_command()
#  * Verifies that a specific command is available in the PATH.
#  * @param {string} cmd - The command to check.
#  */
require_command() {
    local cmd="$1"
    if ! command -v "${cmd}" &>/dev/null; then
        log_error "Required command '${cmd}' not found."
        return 1
    fi
}

# ── YAML Parsing ──────────────────────────────────────────────────────────────
# Shared with lib/common.sh via lib/yaml.sh so both engines stay in sync.
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/lib/yaml.sh"

# ── System Update ─────────────────────────────────────────────────────────────
# /**
#  * setup_core()
#  * Performs initial system update and installs essential tools (yq).
#  */
setup_core() {
    log_step "Updating system"
    check_internet || { log_error "Cannot proceed without internet"; exit 1; }

    if [[ "${SKIP_UPDATE:-false}" == true ]]; then
        log_warn "Skipping system upgrade (--skip-update)"
        if ! run_logged sudo pacman -Sy --noconfirm; then
            log_error "Failed to sync package databases"
            return 1
        fi
    else
        # Update pacman databases and system
        if ! run_logged sudo pacman -Syu --noconfirm; then
            log_error "System update failed"
            return 1
        fi
    fi

    # Ensure yq is installed (used for YAML parsing)
    if ! command -v yq &>/dev/null; then
        log_info "yq not found, installing..."
        if ! run_logged sudo pacman -S --needed --noconfirm yq; then
            log_error "Failed to install yq"
            return 1
        fi
    fi

    log_success "System updated and core tools verified"
}

# /**
#  * ensure_yay()
#  * Installs the yay AUR helper if it's not already available.
#  */
ensure_yay() {
    if ! command -v yay &>/dev/null; then
        log_info "yay not found, installing..."
        if ! run_logged bash "${SCRIPT_DIR}/scripts/install_yay.sh"; then
            log_error "yay installation failed"
            return 1
        fi
    else
        log_success "yay is already installed"
    fi
}
