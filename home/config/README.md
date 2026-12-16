# Application Configurations (`home/config`)

## Overview
Static application dotfiles and editor configuration trees managed by Home Manager and linked into `~/.config/`. Only subdirectories containing executable or programmable source code carry child contracts; static declarative dotfiles (Alacritty, Antigravity IDE, Fastfetch, Niri, Starship, Tmux, Zed) are linked directly from `home/desktop.nix` and `home/shell.nix`.

## Subdirectories & Boundaries
- `nvim`: [./nvim/README.md](./nvim/README.md) - Neovim Lua configuration defining core editor options, Nvim/Tmux navigation keymaps, Catppuccin theming, native Neovim 0.11+ LSP setup with format-on-save, and `nvim-dap` adapters.
