#!/usr/bin/env bash

set -euo pipefail

# Legacy wrapper redirecting to Clipse-backed clipboard script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "${SCRIPT_DIR}/clipboard.sh" "$@"
