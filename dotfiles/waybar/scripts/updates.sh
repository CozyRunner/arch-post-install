#!/usr/bin/env bash

# Arch + AUR update checker for Waybar/Hyprland
# Shows:
#   text     -> repo_count|aur_count
#   tooltip  -> full package list
#   class    -> pending / updated

set -euo pipefail

# ---------- Helpers ----------

get_repo_updates() {
  checkupdates 2>/dev/null || true
}

get_aur_updates() {
  yay -Qua 2>/dev/null || true
}

# Use jq when available for RFC 8259 compliant JSON escaping; fallback handles \, ", tabs, newlines.
json_escape_str() {
  if command -v jq &>/dev/null; then
    jq -Rs . <<< "$1"
  else
    python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$1" 2>/dev/null || {
      local s="$1"
      s="${s//\\/\\\\}"
      s="${s//\"/\\\"}"
      s="${s//$'\t'/\\t}"
      s="${s//$'\n'/\\n}"
      printf '"%s"' "$s"
    }
  fi
}

# ---------- Fetch Updates ----------

repo_list="$(get_repo_updates)"
aur_list="$(get_aur_updates)"

# Count only non-empty lines
repo_count=$(printf "%s\n" "$repo_list" | sed '/^\s*$/d' | wc -l)
aur_count=$(printf "%s\n" "$aur_list" | sed '/^\s*$/d' | wc -l)

# Fix empty output edge case
[[ -z "$repo_list" ]] && repo_count=0
[[ -z "$aur_list" ]] && aur_count=0

total=$((repo_count + aur_count))

# ---------- Status Class ----------

if ((total > 0)); then
  class="pending"
else
  class="updated"
fi

# ---------- Tooltip ----------

tooltip=""

if ((repo_count > 0)); then
  tooltip+="󰮯 Official Repo Updates (${repo_count})"$'\n'"${repo_list}"$'\n\n'
fi

if ((aur_count > 0)); then
  tooltip+="󰣇 AUR Updates (${aur_count})"$'\n'"${aur_list}"$'\n'
fi

if ((total == 0)); then
  tooltip="System is fully updated"
fi

# ---------- Display Text ----------

text="${repo_count}|${aur_count}"

# ---------- JSON Output ----------

if command -v jq &>/dev/null; then
  jq -nc --arg text "$text" --arg tooltip "$tooltip" --arg class "$class" \
    '{text: $text, tooltip: $tooltip, class: $class}'
else
  printf '{"text":%s,"tooltip":%s,"class":%s}\n' \
    "$(json_escape_str "$text")" \
    "$(json_escape_str "$tooltip")" \
    "$(json_escape_str "$class")"
fi
