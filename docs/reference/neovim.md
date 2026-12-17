# 📝 Neovim Architecture & Keymaps

This document outlines the Neovim editor setup declared in [`home/dev.nix`](../../home/dev.nix) and [`home/config/nvim/`](../../home/config/nvim/README.md).

---

## 1. Neovim Configuration Architecture

Neovim is configured through a hybrid Nix / Lua model:
- **Nix Layer ([`home/dev.nix`](../../home/dev.nix))**: Enables `programs.neovim` (`defaultEditor = true`, `viAlias = true`, `vimAlias = true`), packages declarative Vim plugins (`catppuccin-nvim`, `nvim-treesitter` with grammars, `nvim-lspconfig`, `nvim-dap`, `nvim-dap-ui`), and installs language servers into `$PATH`.
- **Lua Layer ([`home/config/nvim/`](../../home/config/nvim/README.md))**: Flat configuration files (`init.lua` embedded via `initLua`, `catppuccin.lua` as plugin config, and `lsp.lua` / `dap.lua` linked to `~/.config/nvim/` and loaded via `dofile` from `init.lua`):
  - `init.lua`: Editor options, insert/normal word-deletion maps, `<Tab>` completion acceptance, split management, seamless Nvim/Tmux `<M-Arrow>` navigation, `CheckExternalChanges` autocmd, and `lsp.lua` / `dap.lua` loaders.
  - `catppuccin.lua`: Applies `colorscheme catppuccin-mocha`.
  - `lsp.lua`: Configures 11 native Neovim 0.11+ `vim.lsp.config` / `vim.lsp.enable` servers, `LspAttach` keymaps, built-in autotrigger completion, and synchronous format-on-save (`BufWritePre`).
  - `dap.lua`: Configures `nvim-dap` + `nvim-dap-ui` adapters and launch configs for Python, Rust, JavaScript, and TypeScript.

---

## 2. Integrated Toolchains & LSPs

The following language servers are configured in [`home/config/nvim/lsp.lua`](../../home/config/nvim/lsp.lua) and/or packaged in [`home/dev.nix`](../../home/dev.nix):

| Language / Format | LSP Server (`lsp.lua`) | Notes / Packaging (`home/dev.nix`) |
| :--- | :--- | :--- |
| **Python** | `pyright`, `ruff` | Resolved per-project (`direnv` / venv); Ruff hover disabled in `on_attach` |
| **Rust** | `rust_analyzer` | `rust-analyzer`, `rustfmt`, `clippy` in `home/dev.nix` |
| **JavaScript / TypeScript** | `ts_ls` | `typescript-language-server`, `prettier` in `home/dev.nix` |
| **Lua** | `lua_ls` | `lua-language-server`, `luacheck` in `home/dev.nix` |
| **Java** | `jdtls` | `jdt-language-server` in `home/dev.nix` |
| **TOML** | `taplo` | `taplo` in `home/dev.nix` |
| **Markdown** | `marksman` | `marksman` in `home/dev.nix` |
| **KDL (Niri)** | `kdl_lsp` | Uses `kdl-lsp` (`root_markers = { '.git' }`) |
| **HTML** | `html` | `vscode-langservers-extracted` in `home/dev.nix` |
| **XML** | `lemminx` | `lemminx` in `home/dev.nix` |
| **Nix** | *(Available in `home/dev.nix`)* | `nil` and `nixd` installed in `$PATH` |

---

## 3. Essential Keybindings

Neovim uses the default leader key (`\`).

### Editing, Splits & Tmux Navigation (`init.lua`)
| Mode | Shortcut | Action |
| :--- | :--- | :--- |
| Insert | `<Tab>` | Accept completion item when popup menu is visible. |
| Insert | `<C-BS>` / `<M-BS>` / `<M-BSpace>` | Delete word backward (start to cursor). |
| Insert / Normal | `<C-Delete>` / `<M-Delete>` | Delete word forward. |
| Insert | `<C-w>` | Delete entire inner word under cursor (`diw`). |
| Normal | `<M-Left>` / `<M-Down>` / `<M-Up>` / `<M-Right>` | Navigate Nvim splits, crossing seamlessly into Tmux panes at edges. |
| Normal | `<leader>\|` / `<leader>-` / `<leader>=` | Vertical split, horizontal split, equalize split sizes. |

### LSP (`lsp.lua`, buffer-local on `LspAttach`)
| Shortcut | Action |
| :--- | :--- |
| `gd` | Go to definition. |
| `gr` | Go to references. |
| `K` | Hover documentation. |
| `<leader>rn` | Rename symbol. |
| `<leader>ca` | Code action. |

### Debugging (`dap.lua`, Normal mode)
| Shortcut | Action |
| :--- | :--- |
| `<F5>` | Start / Continue debugging. |
| `<F9>` / `<leader>b` | Toggle breakpoint. |
| `<leader>B` | Set conditional breakpoint. |
| `<F10>` / `<F11>` / `<F12>` | Step over / Step into / Step out. |
| `<leader>dr` / `<leader>dl` / `<leader>du` | Open DAP REPL / Run last / Toggle DAP UI. |
