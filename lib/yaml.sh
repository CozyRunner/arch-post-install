#!/usr/bin/env bash

# ──────────────────────────────────────────────────────────────────────────────
# Library: yaml.sh
# Description: Single shared YAML parsing layer for both the read-only
#              validator/planner (lib/common.sh) and mutating installer
#              (modules/core.sh).
# ──────────────────────────────────────────────────────────────────────────────

# `yq` is a HARD dependency. The previous grep-based fallback parser computed
# nesting depth with `${key//[^:]}`, which yields 0 for every dot-separated key
# (packages.pacman, user.groups, ...), returning EMPTY for every nested list
# while exiting 0. A loud failure is strictly better than silent corruption, so
# there is no fallback path by design.
#
# Install with: sudo pacman -S --needed yq

YAML_PARSER="${YAML_PARSER:-yq}"

# /**
#  * require_yaml_parser()
#  * Verifies the YAML parser is available. Returns non-zero with an actionable
#  * install hint if missing.
#  */
require_yaml_parser() {
    if ! command -v "${YAML_PARSER}" &>/dev/null; then
        if declare -f log_error &>/dev/null; then
            log_error "Required dependency '${YAML_PARSER}' not found in PATH."
            log_error "Configuration is read from YAML; refusing to continue with a mis-parsed config."
            log_error "Install it with: sudo pacman -S --needed ${YAML_PARSER}"
        else
            echo "Error: required dependency '${YAML_PARSER}' not found in PATH." >&2
            echo "       This tool reads its declarative state from YAML and will" >&2
            echo "       refuse to run rather than operate on a mis-parsed config." >&2
            echo "       Install it with: sudo pacman -S --needed ${YAML_PARSER}" >&2
        fi
        return 1
    fi
    return 0
}

# Validator-side accessors: a missing optional file returns 0 (empty output).
yaml_list_get() {
    local file="$1" key="$2"
    if [[ ! -f "${file}" ]]; then
        return 0
    fi
    require_yaml_parser || return 1
    "${YAML_PARSER}" -r ".${key}[]? // empty" "${file}" 2>/dev/null
}

yaml_value_get() {
    local file="$1" key="$2"
    if [[ ! -f "${file}" ]]; then
        return 0
    fi
    require_yaml_parser || return 1
    "${YAML_PARSER}" -r ".${key} // empty" "${file}" 2>/dev/null
}

# Installer-side accessors: a missing config file is a hard error.
yaml_list() {
    local file="$1" key="$2"
    if [[ ! -f "${file}" ]]; then
        if declare -f log_error &>/dev/null; then
            log_error "Config file not found: ${file}"
        else
            echo "Error: Config file not found: ${file}" >&2
        fi
        return 1
    fi
    require_yaml_parser || return 1
    "${YAML_PARSER}" -r ".${key}[]? // empty" "${file}" 2>/dev/null
}

yaml_value() {
    local file="$1" key="$2"
    if [[ ! -f "${file}" ]]; then
        if declare -f log_error &>/dev/null; then
            log_error "Config file not found: ${file}"
        else
            echo "Error: Config file not found: ${file}" >&2
        fi
        return 1
    fi
    require_yaml_parser || return 1
    "${YAML_PARSER}" -r ".${key} // empty" "${file}" 2>/dev/null
}

_yaml_list_fallback() {
    # Deprecated: retained only to give a clear error to anything that still
    # calls it. See require_yaml_parser() for why the fallback was removed.
    echo "Error: _yaml_list_fallback was removed — 'yq' is a hard dependency." >&2
    return 1
}

_yaml_value_fallback() {
    echo "Error: _yaml_value_fallback was removed — 'yq' is a hard dependency." >&2
    return 1
}
