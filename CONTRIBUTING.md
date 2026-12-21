# Contributing to Arch Linux Post-Installation Workbench

First off, thank you for considering contributing! All participants are expected to follow our [Code of Conduct](CODE_OF_CONDUCT.md).

## How Can I Contribute?

### Reporting Bugs

- Open an issue at [GitHub Issues](https://github.com/CozyRunner/arch-post-install/issues).
- Describe the bug in detail, including steps to reproduce.
- Include relevant logs from `logs/` (redact personal data or hostnames).

### Security Vulnerabilities

Please review [SECURITY.md](SECURITY.md) before reporting security issues.

### Suggesting Enhancements

- Open an issue with the `enhancement` label.
- Explain why the feature would be useful and how it fits the modular engine.

### Pull Requests

1. Fork [https://github.com/CozyRunner/arch-post-install](https://github.com/CozyRunner/arch-post-install) and branch from `main`.
2. Use Conventional Commits (`feat:`, `fix:`, `refactor:`, `docs:`, `test:`) to match repository history.
3. Add or update unit/regression tests in `tests/test_regressions.sh` for bug fixes or new contracts.
4. Keep documentation in sync (`README.md`, `docs/`, `dotfiles/hypr/manuals/`).
5. Run validation before submitting:
   - `make test-fast` (fast loop) or `make test` (all 6 suites)
   - `make lint` (runs `shellcheck -S warning` when installed, syntax checks, slot linter, docs linter, YAML, JSON, Lua, Fish, Rofi, Kitty)
   - `make test-fast` (or `make test` for all 6 suites)
6. By submitting a contribution, you agree that it is licensed under the repository's [MIT License](LICENSE) (or Apache-2.0 for changes under `dotfiles/nvim/`).

## Prerequisites & Development Tools

Required runtime/test tools:
- `bash` (5.0+)
- `git` & `curl`
- `yq` (`kislyuk/yq`, Arch `extra/yq`; hard YAML dependency)
- `jq` (powers `kislyuk/yq`, JSON validation tests & Waybar helpers)

Recommended lint & validation tools (used by `make lint` and GitHub Actions):
- `shellcheck` (static analysis — enforced by CI; Arch ships 0.12+, CI runs 0.11+)
- `python3` (runs `tests/lint_docs.sh` Markdown link & hygiene checks)
- `lua` (`luac -p` for `dotfiles/hypr/**/*.lua`; CI installs `lua5.4`)
- `fish` (`fish -n` for `dotfiles/fish/**/*.fish` & `dotfiles/ohmyposh/*.fish`)
- Optional local-only GUI validators: `rofi` (`-dump-theme`), `kitty` (`+runpy`)

Install on Arch Linux:

```bash
# Core + static analysis & config validators
sudo pacman -S --needed git curl yq jq shellcheck python lua fish

# Alternative prebuilt ShellCheck binary (no Haskell deps)
yay -S --needed shellcheck-bin
```

Install on Ubuntu / Debian (mirrors `.github/workflows/lint.yml`):

```bash
sudo apt-get update && sudo apt-get install -y --no-install-recommends jq yq lua5.4 fish shellcheck
```

Optional local Git pre-commit hook (not tracked in Git):

```bash
cat > .git/hooks/pre-commit <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
bash tests/lint_check_slots.sh
bash tests/lint_docs.sh
make lint
EOF
chmod +x .git/hooks/pre-commit
```

## Style Guide & Engineering Conventions

- 4-space indentation in Bash scripts.
- Use `[[ ... ]]` instead of `[ ... ]`.
- Quote variables (`"${VAR}"`).
- Use `$(...)` instead of backticks.
- Use `set -euo pipefail` in scripts.
- Avoid `cmd | grep -q ...` and `echo "${var}" | grep -q ...` under `pipefail` — ShellCheck 0.12+ flags this as **`SC2337`** (SIGPIPE race). Use `grep -q ... < <(cmd)` or `grep -q ... <<< "${var}"` instead.
- Use `run_logged` (from `modules/core.sh`), not `cmd | tee -a "$LOG_FILE"` inside `if` statements — Makefile callers source `core.sh` without `pipefail`, so `if ... | tee` silently masks failures.
- Use `log_info`, `log_success`, `log_warn`, `log_error`, and `log_step` from `modules/core.sh`.
- Comment non-obvious logic.

## Check Framework & Remediation Contract

When adding or modifying check scripts in `scripts/check/`:

- Define **both** `check_<cat>()` and `health_<cat>()`, and register `<cat>` in `ALL_CATEGORIES` inside `bin/arch-postinstall`.
- Follow the 7-argument contract for `warn` and `fail`:
  ```bash
  warn <category> <name> <message> <details> <fix_cmd> <expected> <current>
  fail <category> <name> <message> <details> <fix_cmd> <expected> <current>
  ```
- **Never put a remediation command in slot 4 (`details`)** — it belongs in slot 5 (`fix_cmd`).
- Remediations must satisfy `fix_cmd_is_safe` (`lib/checks.sh`): no `$`, backticks, `;`, `<`, `>`, or unallowlisted commands (update `FIX_CMD_ALLOWED_CMDS` when adding a new binary).
- Run `bash tests/lint_check_slots.sh` before submitting.

## Testing & Linting

```bash
make test                      # All 6 test suites (run to see current assertion counts)
make test-fast                 # Fast loop (excludes live systemd test_plan.sh)
bash tests/test_regressions.sh # Fast unit/regression subset
bash tests/lint_check_slots.sh # Static linter for check slot contracts
bash tests/lint_docs.sh        # Markdown link, fence & manual width checks
make lint                      # ShellCheck + slot/docs linters + bash -n + config checks
```

> **Note:** `make lint` runs `shellcheck -S warning` when installed locally (exiting non-zero on warnings) and prints an install hint when absent. **GitHub Actions (`.github/workflows/lint.yml`) runs `make lint` with `shellcheck`, `lua5.4`, `fish`, `yq`, `jq`, and `lint_docs.sh`.** For `tests/test_plan.sh` and other host-dependent tests, isolate `config/base.yaml` using `CONFIG_DIR=<tmp>` rather than `--config` (which only overrides the profile config).

Adding a new test file requires adding it to the hardcoded `SUITES=(...)` array in `tests/test_runner.sh`.

## Modularity & Desktop Conventions

- **Packages / Configs:** Update `config/base.yaml` or `config/hyprland.yaml` (YAML parsing lives in shared `lib/yaml.sh`).
- **Dotfiles:** Place directory under `dotfiles/` **and** add its name to `dotfiles:` in `config/hyprland.yaml`.
- **Hyprland:** Targets **0.55+ Lua** (`dotfiles/hypr/hyprland.lua`). Do not add new `.conf` files.
- **Profiles:** Add a script under `profiles/` (auto-globbed by `install.sh`).

Refer to [ARCHITECTURE.md](ARCHITECTURE.md) and [docs/KNOWLEDGE_BASE.md](docs/KNOWLEDGE_BASE.md) for more details.
