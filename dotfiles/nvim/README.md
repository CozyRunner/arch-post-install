# 💤 Neovim Configuration (LazyVim)

A modern, high-performance [Neovim](https://neovim.io) setup powered by [LazyVim](https://lazyvim.github.io), tailored for fast startup, comprehensive LSP code intelligence, and seamless integration with the desktop theming engine.

---

## 🚀 Key Features

- ⚡ **Blazing Fast**: Modular plugin management via [lazy.nvim](https://github.com/folke/lazy.nvim) with lazy-loading on demand.
- 🔍 **Fuzzy Finding**: [Telescope](https://github.com/nvim-telescope/telescope.nvim) (`lua/plugins/telescope.lua`) for file, buffer, and symbol searches.
- 💡 **IDE Intelligence**: Built-in LSP support with automated Mason installer, LazyVim completion defaults, and rich diagnostics.
- 🌲 **Tree-sitter**: Modern syntax highlighting and AST-based code motions (`lua/plugins/treesitter.lua`).
- 🎨 **Adaptive Light/Dark Mode**: `lua/config/options.lua` reads `~/.cache/theme_mode` to set `vim.opt.background` (`dark`/`light`) with `catppuccin` (`lua/plugins/catppuccin.lua`). Full multi-scheme switching is not managed by `sync_theme.sh`.
- 📁 **File Explorer**: [Neo-tree](https://github.com/nvim-neo-tree/neo-tree.nvim) with git status indicators and file operations.
- ⌨️ **Keybind Discovery**: [Which-Key](https://github.com/folke/which-key.nvim) for real-time popup keybinding hints.

---

## 📂 Directory Structure

```text
~/.config/nvim/
├── init.lua                 # Entry point loading lazy.nvim
├── LICENSE                  # Apache License 2.0 (LazyVim starter origin)
├── lazy-lock.json           # Exact lockfile for reproducible plugin versions
├── lazyvim.json             # LazyVim state & extras configuration
│
└── lua/
    ├── config/
    │   ├── autocmds.lua     # Custom autocommands
    │   ├── keymaps.lua      # Custom user key mappings
    │   ├── lazy.lua         # LazyVim bootstrap & options
    │   └── options.lua      # Vim option overrides & theme_mode background sync
    │
    └── plugins/             # Custom plugin specs & overrides
        ├── avante.lua       # AI coding assistant integration
        ├── catppuccin.lua   # Catppuccin colorscheme configuration
        ├── example.lua      # Upstream LazyVim example spec
        ├── lint.lua         # Linter configuration
        ├── live-server.lua  # Local web dev live-server plugin
        ├── markdown-preview.lua # Browser-based Markdown preview
        ├── telescope.lua    # Telescope fuzzy finder overrides
        └── treesitter.lua   # Tree-sitter parser & highlight config
```

---

## ⌨️ Essential Keybindings

| Keybinding | Mode | Action |
|---|---|---|
| `<leader>` | Normal | **Spacebar** (Leader key) |
| `<leader>e` | Normal | Toggle File Explorer (Neo-tree) |
| `<leader>ff` | Normal | Find Files (Telescope) |
| `<leader>fg` / `<leader>sg` | Normal | Live Grep in Codebase |
| `<leader>fb` / `<leader><space>` | Normal | Find Open Buffers |
| `<leader>cf` | Normal | Format Document (conform.nvim / LSP) |
| `<leader>ca` | Normal | Code Action at cursor |
| `<leader>cr` | Normal | Rename Symbol (LSP) |
| `gd` | Normal | Goto Definition |
| `gr` | Normal | Goto References |
| `K` | Normal | Hover Documentation |
| `<leader>bd` | Normal | Close Active Buffer |
| `<leader>qq` | Normal | Quit Neovim |
| `<leader>l` | Normal | Open Lazy Plugin Manager |
| `<leader>m` | Normal | Open Mason Package Manager |

---

## 🧩 Managing Plugins & Language Servers

- **Update Plugins**: Run `:Lazy` and press `U` or run `:Lazy update`.
- **Install LSPs / Formatters**: Run `:Mason` to browse and install language servers, linters, and formatters.
- **Health Check**: Run `:checkhealth` to verify all dependencies and clipboard integration.
