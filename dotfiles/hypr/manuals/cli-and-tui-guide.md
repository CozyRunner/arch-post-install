# CLI Tools, TUI Suite & System-Health Manual

Quick reference for the post-install validation workbench, terminal utilities, and `glow` markdown reader.

---

## 1. Post-Install Workbench (`arch-postinstall` & `make`)

Run from the repository root (`~/arch-post-install`):

| Command | Purpose |
|---|---|
| `make checklist` | Pre-flight checks before setup (`MODE=full\|base\|dotfiles`) |
| `./install.sh -d` | Safe, rootless dry-run preview (`make plan`) |
| `./install.sh` | Interactive setup (`full`/`base`/`dotfiles`) with checklist |
| `./bin/arch-postinstall check` | Check OS, boot, packages, units, FS, security & desktop |
| `./bin/arch-postinstall health` | Inspect live daemons, failed units, thermals & network |
| `./bin/arch-postinstall doctor` | Show expected vs current state and suggested fix commands |
| `./bin/arch-postinstall doctor --fix` | Interactively apply allowlisted fixes (`make fix`) |
| `./bin/arch-postinstall drift --export` | Find undeclared packages; emit YAML snippet |
| `make clean-backups` | Prune `~/.config-backup-*` snapshots (keeps newest 3) |
| `make lint` | Syntax, slot linter, YAML, JSON, Lua, Fish, Rofi & Kitty |
| `make test` | Run automated test suites (`make test-fast` for quick loop) |

Add `--json` (`JSON=1` with `make`) to `check`, `health`, `doctor`, `status`, `plan`, or `drift` for machine-readable output.

---

## 2. Terminal & TUI Hub (`SUPER + ALT + P`)

| App | Launch / Purpose |
|---|---|
| `glow` | Command-line & interactive TUI markdown viewer (`~/.config/hypr/scripts/manuals.sh`) |
| `spm` | Interactive Arch/AUR package browser (`SUPER + SHIFT + P`) |
| `btop` | System & process monitor (`CTRL + SHIFT + Escape`) |
| `yazi` / `superfile` | Terminal file managers with previews |
| `lazygit` / `lazydocker` | Interactive Git & Docker container TUIs |
| `calcure` | Calendar & task manager (`tui_app.sh calcure`) |
| `tjournal` | Terminal journal & notes (`SUPER + SHIFT + J`) |
| `posting` | Terminal HTTP/REST API client |
| `wiremix` | PipeWire audio mixer TUI |
| `impala` / `bluetui` | Wi-Fi & Bluetooth TUI managers |
| `ncdu` / `dust` | Disk usage analyzers |
| `zellij` | Terminal workspace multiplexer |
| `atuin`, `zoxide`, `eza`, `bat`, `rg`, `fd`, `fzf` | Shell history, `cd`, modern CLI tools |

---

## 3. Using `glow` (Markdown Renderer)

Render any markdown file or browse documentation directories directly in the terminal:

```bash
# Render a file with interactive pager & theme matching current light/dark mode
glow -p -s light README.md
glow -p -s dark docs/KNOWLEDGE_BASE.md

# Browse all markdown files in a directory with the TUI
glow ~/.config/hypr/manuals
glow -t ~/arch-post-install
```

### Glow Pager & TUI Controls

- `j` / `k` or `↑` / `↓` — Scroll line by line
- `d` / `u` or `Space` / `b` — Half-page / page down & up
- `g` / `G` — Jump to top / bottom
- `/` — Search inside document (`n` / `N` for next/previous match)
- `e` — Edit current file in `$EDITOR` (TUI mode)
- `?` — Toggle full help overlay
- `q` or `Esc` — Quit
