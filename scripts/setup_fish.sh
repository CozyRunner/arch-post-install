#!/usr/bin/env bash

# ─────────────────────────────────────────────
# setup_fish.sh — Install and configure Fish
# ─────────────────────────────────────────────

set -euo pipefail

FISHER_URL="https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish"

echo "[INFO] Setting up Fish..."

# Install fish
if ! command -v fish &>/dev/null; then
    sudo pacman -S --needed --noconfirm fish
fi

# Set Fish as default shell (via sudo to avoid interactive PAM password prompt)
fish_path="$(command -v fish)"
if [[ -n "${fish_path}" && "$(getent passwd "${USER}" | cut -d: -f7)" != "${fish_path}" ]]; then
    echo "[INFO] Setting Fish as default shell..."
    sudo chsh -s "${fish_path}" "${USER}"
    echo "[OK] Default shell changed to Fish."
else
    echo "[OK] Fish is already the default shell."
fi

# Optional: Install Fisher (plugin manager) if not already provided (e.g. base mode)
if [[ ! -f "${HOME}/.config/fish/functions/fisher.fish" ]]; then
    echo "[INFO] Installing Fisher plugin manager..."

    fisher_dir="${HOME}/.config/fish"
    mkdir -p "${fisher_dir}/functions"

    if curl -fsSL "${FISHER_URL}" -o "${fisher_dir}/functions/fisher.fish"; then
        echo "[OK] Fisher downloaded."
    else
        echo "[ERROR] Failed to download Fisher."
        exit 1
    fi
fi

# Note: Starship prompt is configured via dotfiles/fish/conf.d/tools.fish
if command -v starship &>/dev/null; then
    echo "[OK] Starship prompt detected."
fi

echo "[OK] Fish setup complete."
