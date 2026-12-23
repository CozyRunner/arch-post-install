.PHONY: help install full base dotfiles packages fonts fish flatpak lint clean clean-backups check health doctor fix status plan drift checklist test test-fast restore prereq zram btrfs firewall

help: ## Show this help
	@echo ""
	@echo "  Arch Post-Install Workbench & System-Health Engine"
	@echo "  ──────────────────────────────────────────────────"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'
	@echo ""
	@echo "  Flags:"
	@echo "    V=1              Enable verbose mode"
	@echo "    JSON=1           Enable JSON output format"
	@echo "    DRY=1            Dry-run mode (preview only)"
	@echo ""
	@echo "  Examples:"
	@echo "    make check       Run declarative post-install validation"
	@echo "    make health      Run runtime system-health checks"
	@echo "    make doctor      Run diagnostic intelligence engine"
	@echo "    make fix         Interactively apply diagnostic remediations"
	@echo "    make status      Run full system status scorecard"
	@echo "    make test        Execute automated test suite"
	@echo "    make full V=1    Verbose full install"

install: ## Run interactive installer
	@chmod +x install.sh bin/arch-postinstall
	@bash install.sh $(if $(V),-v,) $(if $(DRY),-d,)

full: ## Full install (base + Hyprland + dotfiles + optimizations)
	@chmod +x install.sh bin/arch-postinstall
	@bash install.sh $(if $(V),-v,) $(if $(DRY),-d,) full

base: ## Install base packages only (no DE)
	@chmod +x install.sh bin/arch-postinstall
	@bash install.sh $(if $(V),-v,) $(if $(DRY),-d,) base

dotfiles: ## Deploy dotfiles only
	@chmod +x install.sh bin/arch-postinstall
	@bash install.sh $(if $(V),-v,) $(if $(DRY),-d,) dotfiles

check: ## Run post-installation declarative configuration validation
	@chmod +x bin/arch-postinstall
	@./bin/arch-postinstall check $(if $(V),-v,) $(if $(JSON),--json,)

health: ## Run runtime system-health and service daemon checks
	@chmod +x bin/arch-postinstall
	@./bin/arch-postinstall health $(if $(V),-v,) $(if $(JSON),--json,)

doctor: ## Diagnose system issues and display suggested remediation commands
	@chmod +x bin/arch-postinstall
	@./bin/arch-postinstall doctor $(if $(V),-v,) $(if $(JSON),--json,)

fix: ## Interactively apply suggested remediation commands from doctor
	@chmod +x bin/arch-postinstall
	@./bin/arch-postinstall fix $(if $(V),-v,)

status: ## Run full status dashboard (configuration validation + runtime health)
	@chmod +x bin/arch-postinstall
	@./bin/arch-postinstall status $(if $(V),-v,) $(if $(JSON),--json,)

plan: ## Generate dry-run execution plan without modifying system state
	@chmod +x bin/arch-postinstall
	@./bin/arch-postinstall plan $(if $(V),-v,) $(if $(JSON),--json,) $(if $(PROFILE),--profile $(PROFILE),) $(if $(CONFIG),--config $(CONFIG),)

drift: ## Detect explicitly installed packages missing from YAML configs
	@chmod +x bin/arch-postinstall
	@./bin/arch-postinstall drift $(if $(JSON),--json,) $(if $(PROFILE),--profile $(PROFILE),) $(if $(CONFIG),--config $(CONFIG),)

checklist: ## Run pre-flight checklist before installation
	@chmod +x scripts/checklist.sh
	@bash scripts/checklist.sh $(if $(MODE),--mode $(MODE),) $(if $(PROFILE),--profile $(PROFILE),)

test: ## Execute complete test suite
	@chmod +x tests/test_runner.sh tests/*.sh
	@bash tests/test_runner.sh

test-fast: ## Run fast unit/CLI test suites (excludes live systemd plan tests)
	@chmod +x tests/*.sh
	@bash tests/test_regressions.sh && bash tests/test_framework.sh && bash tests/test_cli.sh && bash tests/test_json.sh && bash tests/test_categories.sh

prereq: ## Check for missing prerequisites
	@echo "Checking required commands..."
	@missing=0; \
	for cmd in sudo pacman git curl yq jq; do \
		if command -v $$cmd >/dev/null 2>&1; then \
			echo "  [OK] $$cmd"; \
		else \
			echo "  [MISSING] $$cmd"; \
			missing=1; \
		fi \
	done; \
	for cmd in shellcheck luac; do \
		if command -v $$cmd >/dev/null 2>&1; then \
			echo "  [OK] $$cmd (lint)"; \
		else \
			echo "  [OPTIONAL] $$cmd (lint — install for static checks)"; \
		fi \
	done; \
	echo "Done."; \
	if [ $$missing -ne 0 ]; then \
		echo ""; \
		echo "Install the missing packages before running the engine:"; \
		echo "  sudo pacman -S --needed git yq jq"; \
		echo "(yq is a hard dependency — configuration is read only through it)"; \
		exit 1; \
	fi

zram: ## Setup ZRAM swap
	@bash -c 'source modules/core.sh && source modules/system.sh && setup_zram'

btrfs: ## Setup Btrfs Snapper automated snapshots
	@bash -c 'source modules/core.sh && source modules/btrfs.sh && setup_btrfs_snapshots'

firewall: ## Setup UFW firewall
	@bash -c 'source modules/core.sh && source modules/system.sh && setup_firewall'

packages: ## Install Hyprland packages only
	@bash -c 'source modules/core.sh && source modules/packages.sh && install_packages_from_config config/hyprland.yaml'

fonts: ## Install fonts
	@chmod +x scripts/fonts.sh
	@bash scripts/fonts.sh

fish: ## Setup Fish + Fisher
	@chmod +x scripts/setup_fish.sh
	@bash scripts/setup_fish.sh

lint: ## Run shellcheck, slot linter, docs linter, syntax, YAML, JSON, Lua, Fish, Rofi, and Kitty checks
	@echo "Running shellcheck..."
	@if command -v shellcheck >/dev/null 2>&1; then \
		shellcheck -S warning bin/arch-postinstall install.sh lib/*.sh modules/*.sh profiles/*.sh scripts/*.sh scripts/check/*.sh dotfiles/hypr/scripts/*.sh dotfiles/waybar/scripts/*.sh dotfiles/rofi/theme-toggle.sh dotfiles/yazi/preview.sh tests/*.sh || exit 1; \
	else \
		echo "shellcheck not installed. Install with: sudo pacman -S shellcheck"; \
	fi
	@echo "Checking bash syntax..."
	@for f in bin/arch-postinstall install.sh lib/*.sh modules/*.sh profiles/*.sh scripts/*.sh scripts/check/*.sh dotfiles/hypr/scripts/*.sh dotfiles/waybar/scripts/*.sh dotfiles/rofi/theme-toggle.sh dotfiles/yazi/preview.sh tests/*.sh; do bash -n "$$f" || exit 1; done
	@echo "Checking check-script remediation slots..."
	@bash tests/lint_check_slots.sh
	@echo "Checking documentation hygiene..."
	@bash tests/lint_docs.sh
	@echo "Validating YAML configs..."
	@for f in config/*.yaml; do yq '.' "$$f" >/dev/null || exit 1; done
	@echo "Validating strict JSON configs..."
	@for f in dotfiles/swaync/config.json dotfiles/clipse/config.json dotfiles/clipse/custom_theme.json dotfiles/hypr/menus/*.json dotfiles/ohmyposh/latte.omp.json dotfiles/ohmyposh/mocha.omp.json dotfiles/ohmyposh/palettes.json dotfiles/ohmyposh/theme.json dotfiles/waybar/config.jsonc dotfiles/waybar/config-minimal.jsonc; do jq empty "$$f" >/dev/null || exit 1; done
	@if command -v luac >/dev/null 2>&1; then \
		echo "Validating Lua configs..."; \
		for f in dotfiles/hypr/*.lua dotfiles/hypr/config/*.lua dotfiles/hypr/config/keybinds/*.lua dotfiles/hypr/themes/presets/*.lua; do luac -p "$$f" || exit 1; done; \
	fi
	@if command -v fish >/dev/null 2>&1; then \
		echo "Validating Fish scripts..."; \
		for f in dotfiles/fish/*.fish dotfiles/fish/conf.d/*.fish dotfiles/fish/functions/*.fish dotfiles/fish/themes/*.fish dotfiles/ohmyposh/*.fish; do fish -n "$$f" || exit 1; done; \
	fi
	@if command -v rofi >/dev/null 2>&1; then \
		echo "Validating Rofi themes..."; \
		for f in dotfiles/rofi/*.rasi; do err=$$(rofi -theme "$$f" -dump-theme 2>&1 >/dev/null || true); [ -z "$$err" ] || { echo "$$err"; exit 1; }; done; \
	fi
	@if command -v kitty >/dev/null 2>&1; then \
		echo "Validating Kitty config..."; \
		kitty +runpy 'import sys; from kitty.config import load_config; errs = []; load_config("dotfiles/kitty/kitty.conf", accumulate_bad_lines=errs); errs and print("\n".join(str(e) for e in errs)); sys.exit(1 if errs else 0)'; \
	fi
	@echo "Done."

flatpak: ## Install Flatpak and Flathub apps
	@bash -c 'source modules/core.sh && source modules/flatpak.sh && setup_flatpak'

restore: ## Restore configs from latest backup
	@echo "Looking for backups in ~/.config-backup-*..."
	@latest=$$(ls -dt ~/.config-backup-* 2>/dev/null | head -1); \
	if [ -z "$$latest" ]; then \
		echo "  No backups found."; \
		exit 1; \
	fi; \
	echo "  Found: $$latest"; \
	echo "  Contents:"; ls "$$latest"; \
	echo ""; \
	read -rp "  Restore all configs from this backup? [y/N]: " yn; \
	case "$$yn" in \
		[Yy]*) \
			for dir in "$$latest"/*/; do \
				name=$$(basename "$$dir"); \
				dest="$$HOME/.config/$$name"; \
				if [ -L "$$dest" ]; then \
					rm "$$dest"; \
				elif [ -d "$$dest" ]; then \
					mv "$$dest" "$${dest}.overridden-$$(date +%s)"; \
				fi; \
				cp -r "$$dir" "$$dest"; \
				echo "  Restored: $$name"; \
			done; \
			echo "  Done. Log out and back in to apply.";; \
		*) \
			echo "  Aborted.";; \
	esac

clean-backups: ## Prune ~/.config-backup-* directories, keeping newest 3
	@bash -c 'source modules/core.sh && source modules/dotfiles.sh && prune_dotfile_backups'

clean: ## Remove logs
	@rm -rf logs/*
	@echo "Logs cleared."
