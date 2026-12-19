#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Library: drift.sh
# Description: Detects package drift between explicitly installed system
#              packages (pacman -Qqe / pacman -Qqm) and declarative YAML specs.
# ──────────────────────────────────────────────────────────────────────────────

if [[ -z "${LIB_DIR:-}" ]]; then
    # shellcheck disable=SC1091
    source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"
fi
if [[ -z "${C_BOLD+x}" ]]; then
    # shellcheck disable=SC1091
    source "${LIB_DIR}/output.sh"
fi

# Collect declared packages (native + AUR) from active configs into associative sets.
execute_drift() {
    local target_profile="${PROFILE:-hyprland}"
    local base_config="${CONFIG_DIR}/base.yaml"
    local profile_config="${CUSTOM_CONFIG:-${CONFIG_DIR}/${target_profile}.yaml}"

    if [[ -n "${CUSTOM_CONFIG:-}" && ! -f "${CUSTOM_CONFIG}" ]]; then
        echo "Error: Configuration file not found: ${CUSTOM_CONFIG}" >&2
        return 3
    fi

    if ! command_exists pacman; then
        echo "Error: pacman is required for package drift detection." >&2
        return 4
    fi

    declare -A declared_pacman=()
    declare -A declared_aur=()
    declare -A declared_flatpak=()

    local cfg pkg
    for cfg in "${base_config}" "${profile_config}"; do
        [[ -f "${cfg}" ]] || continue
        if ! yq '.' "${cfg}" >/dev/null 2>&1; then
            echo "Error: invalid YAML syntax in ${cfg}" >&2
            return 4
        fi
        while IFS= read -r pkg; do
            [[ -n "${pkg}" && ! "${pkg}" =~ ^# ]] && declared_pacman["${pkg}"]=1
        done < <(yaml_list_get "${cfg}" "packages.pacman")

        while IFS= read -r pkg; do
            [[ -n "${pkg}" && ! "${pkg}" =~ ^# ]] && declared_aur["${pkg}"]=1
        done < <(yaml_list_get "${cfg}" "packages.aur")

        while IFS= read -r pkg; do
            [[ -n "${pkg}" && ! "${pkg}" =~ ^# ]] && declared_flatpak["${pkg}"]=1
        done < <(yaml_list_get "${cfg}" "packages.flatpak")
    done

    declare -A installed_foreign=()
    local -a drift_pacman=()
    local -a drift_aur=()
    local -a drift_flatpak=()

    while IFS= read -r pkg; do
        [[ -z "${pkg}" ]] && continue
        installed_foreign["${pkg}"]=1
        if [[ -z "${declared_aur["${pkg}"]:-}" && -z "${declared_pacman["${pkg}"]:-}" ]]; then
            drift_aur+=("${pkg}")
        fi
    done < <(pacman -Qqem 2>/dev/null | sort -u || true)

    while IFS= read -r pkg; do
        [[ -z "${pkg}" ]] && continue
        [[ -n "${installed_foreign["${pkg}"]:-}" ]] && continue
        if [[ -z "${declared_pacman["${pkg}"]:-}" && -z "${declared_aur["${pkg}"]:-}" ]]; then
            drift_pacman+=("${pkg}")
        fi
    done < <(pacman -Qqe 2>/dev/null | sort -u || true)

    if command_exists flatpak; then
        while IFS= read -r pkg; do
            [[ -z "${pkg}" ]] && continue
            if [[ -z "${declared_flatpak["${pkg}"]:-}" ]]; then
                drift_flatpak+=("${pkg}")
            fi
        done < <(flatpak list --app --columns=application 2>/dev/null | sort -u || true)
    fi

    if [[ "${JSON_OUTPUT:-false}" == true ]]; then
        _render_drift_json
    elif [[ "${DRIFT_EXPORT:-false}" == true ]]; then
        _render_drift_yaml
    else
        _render_drift_text
    fi
    return 0
}

_render_drift_yaml() {
    printf 'packages:\n'
    printf '  pacman:\n'
    local pkg
    for pkg in "${drift_pacman[@]}"; do
        printf '    - %s\n' "${pkg}"
    done
    printf '  aur:\n'
    for pkg in "${drift_aur[@]}"; do
        printf '    - %s\n' "${pkg}"
    done
    if [[ ${#drift_flatpak[@]} -gt 0 ]]; then
        printf '  flatpak:\n'
        for pkg in "${drift_flatpak[@]}"; do
            printf '    - %s\n' "${pkg}"
        done
    fi
}

_render_drift_json() {
    local profile_esc pkg esc i total
    json_escape_var profile_esc "${PROFILE:-hyprland}"

    printf '{\n'
    printf '  "schema_version": "1.0.0",\n'
    printf '  "profile": "%s",\n' "${profile_esc}"
    printf '  "counts": {\n'
    printf '    "pacman": %d,\n' "${#drift_pacman[@]}"
    printf '    "aur": %d\n' "${#drift_aur[@]}"
    printf '  },\n'

    printf '  "untracked_pacman": ['
    total=${#drift_pacman[@]}
    i=0
    for pkg in "${drift_pacman[@]}"; do
        i=$((i + 1))
        json_escape_var esc "${pkg}"
        [[ ${i} -gt 1 ]] && printf ', '
        printf '"%s"' "${esc}"
    done
    printf '],\n'

    printf '  "untracked_aur": ['
    total=${#drift_aur[@]}
    i=0
    for pkg in "${drift_aur[@]}"; do
        i=$((i + 1))
        json_escape_var esc "${pkg}"
        [[ ${i} -gt 1 ]] && printf ', '
        printf '"%s"' "${esc}"
    done
    printf ']\n'
    printf '}\n'
}

_render_drift_text() {
    echo -e "${C_BOLD}Package Drift Report${C_RESET} (explicitly installed vs YAML)\n"

    echo -e "${C_CYAN}Untracked Official Repository Packages (${#drift_pacman[@]}):${C_RESET}"
    if [[ ${#drift_pacman[@]} -eq 0 ]]; then
        echo -e "  ${C_GREEN}✓ None — all explicit native packages are declared.${C_RESET}"
    else
        local pkg
        for pkg in "${drift_pacman[@]}"; do
            echo -e "  ${C_YELLOW}+${C_RESET} ${pkg}"
        done
    fi
    echo ""

    echo -e "${C_CYAN}Untracked AUR / Foreign Packages (${#drift_aur[@]}):${C_RESET}"
    if [[ ${#drift_aur[@]} -eq 0 ]]; then
        echo -e "  ${C_GREEN}✓ None — all explicit foreign packages are declared.${C_RESET}"
    else
        local pkg
        for pkg in "${drift_aur[@]}"; do
            echo -e "  ${C_YELLOW}+${C_RESET} ${pkg}"
        done
    fi
    if [[ ${#drift_flatpak[@]} -gt 0 ]]; then
        echo ""
        echo -e "${C_CYAN}Untracked Flatpak Applications (${#drift_flatpak[@]}):${C_RESET}"
        local pkg
        for pkg in "${drift_flatpak[@]}"; do
            echo -e "  ${C_YELLOW}+${C_RESET} ${pkg}"
        done
    fi
    echo ""
    echo -e "Tip: Run ${C_BOLD}arch-postinstall drift --export${C_RESET} for copy-paste YAML snippets."
}
