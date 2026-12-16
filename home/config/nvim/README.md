# Neovim Lua Configuration (`home/config/nvim`)

## Overview
Declarative Neovim Lua configuration providing core editor options, word-editing and Tmux-aware split navigation keymaps, Catppuccin Mocha theming, native Neovim 0.11+ LSP setup with auto-completion and format-on-save, and `nvim-dap` / `nvim-dap-ui` debugging adapters for Python, Rust, JavaScript, and TypeScript.

## Interface
- `[init.lua:vim.opt.number]` / `[init.lua:vim.opt.relativenumber]` / `[init.lua:vim.opt.shiftwidth]` / `[init.lua:vim.opt.tabstop]` / `[init.lua:vim.opt.expandtab]` / `[init.lua:vim.opt.smartindent]` / `[init.lua:vim.opt.wrap]` / `[init.lua:vim.opt.termguicolors]` / `[init.lua:vim.opt.completeopt]` / `[init.lua:vim.opt.autoread]` Core editor options (2-space indentation, spaces for tabs, no wrap, 24-bit colors, `{"menu", "menuone", "noinsert"}`, autoread).
- `[init.lua:vim.keymap.set]` Insert-mode `<Tab>` (expr, accepts popup menu with `<C-y>` when `pumvisible() == 1`), word-deletion maps (`<C-BS>`, `<M-BS>`, `<M-BSpace>` -> `<C-w>`, `<C-Delete>`/`<M-Delete>` -> `<C-o>de`, `<C-w>` -> `<C-o>diw`), Normal-mode word-deletion maps (`de`, `db`), split management (`<leader>|`, `<leader>-`, `<leader>=`), and `<M-Left|Down|Up|Right>` seamless Nvim/Tmux pane navigation (`navigate`).
- `[init.lua:CheckExternalChanges]` Autocmd group triggering `vim.cmd('checktime')` on `FocusGained`, `BufEnter`, and `CursorHold`.
- `[init.lua:lsp_config_path]` / `[init.lua:dap_config_path]` Startup loaders executing `<stdpath('config')>/lsp.lua` and `<stdpath('config')>/dap.lua` via `dofile` when readable.
- `[catppuccin.lua:vim.cmd]` Loads optional `catppuccin-nvim` pack and applies `colorscheme catppuccin-mocha`.
- `[dap.lua:vim.keymap.set]` Normal-mode debug keymaps: `<F5>` (`continue`), `<F9>` / `<leader>b` (`toggle_breakpoint`), `<F10>` (`step_over`), `<F11>` (`step_into`), `<F12>` (`step_out`), `<leader>B` (conditional breakpoint via `vim.ui.input`), `<leader>dr` (`repl.open`), `<leader>dl` (`run_last`), and conditionally `<leader>du` (`dapui.toggle`).
- `[dap.lua:dapui.setup]` Initializes `nvim-dap-ui` and binds `dap.listeners` (`after.event_initialized`, `before.event_terminated`, `before.event_exited`) under `'dapui_config'`.
- `[dap.lua:dap.adapters.python]` / `[dap.lua:dap.configurations.python]` Registers `python -m debugpy.adapter` and `'Launch File'` launch config with dynamic `pythonPath`.
- `[dap.lua:dap.adapters.codelldb]` / `[dap.lua:dap.configurations.rust]` Registers `codelldb --port ${port}` server adapter and `'Launch Rust Binary'` config prompting under `<cwd>/target/debug/`.
- `[dap.lua:dap.adapters.node2]` / `[dap.lua:dap.configurations.javascript]` / `[dap.lua:dap.configurations.typescript]` Registers `node` `node-debug2-adapter` and `'Launch Node File'` config shared by JavaScript and TypeScript.
- `[lsp.lua:vim.lsp.config]` Configures and enables 11 native LSP servers via `vim.lsp.enable`: `pyright`, `ruff` (hover disabled in `on_attach`), `rust_analyzer`, `ts_ls`, `lua_ls`, `jdtls`, `taplo`, `marksman`, `kdl_lsp` (`cmd={'kdl-lsp'}`, `filetypes={'kdl'}`, `root_markers={'.git'}`), `html`, and `lemminx`.
- `[lsp.lua:UserLspConfig]` `LspAttach` autocmd installing buffer-local Normal-mode keymaps (`gd`, `K`, `<leader>rn`, `<leader>ca`, `gr`), enabling `[lsp.lua:vim.lsp.completion.enable]` (`autotrigger=true`), and attaching synchronous `[lsp.lua:vim.lsp.buf.format]` on `BufWritePre`.

## Invariants
- `[init.lua:vim.keymap.set]` Insert-mode `<C-BS>`, `<M-BS>`, and `<M-BSpace>` rely on `vim.keymap.set` defaulting to `noremap=true` so `<C-w>` invokes native backward-kill-word instead of recursing into the custom insert-mode `<C-w>` (`<C-o>diw`) mapping.
- `[init.lua:navigate]` Invokes `tmux select-pane` only when `vim.cmd('wincmd ' .. direction)` leaves `vim.api.nvim_get_current_win()` unchanged and `vim.env.TMUX` is set.
- `[init.lua:CheckExternalChanges]` Guards `vim.cmd('checktime')` with `vim.fn.getcmdwintype() == ''` to avoid running inside a command-line window.
- `[init.lua:lsp_config_path]` and `[init.lua:dap_config_path]` Guard `dofile(...)` behind `vim.fn.filereadable(...) == 1`.
- `[catppuccin.lua:vim.cmd]` Executes `packadd catppuccin-nvim` before `colorscheme catppuccin-mocha`.
- `[dap.lua:dap]` Guards all DAP configuration behind `pcall(require, 'dap')`, returning early if `nvim-dap` is absent; `[dap.lua:dapui]` similarly guards UI setup and `<leader>du` behind `pcall(require, 'dapui')`.
- `[dap.lua:vim.keymap.set]` Conditional breakpoint (`<leader>B`) calls `dap.set_breakpoint(input)` only when `vim.ui.input` yields a truthy value.
- `[dap.lua:dap.configurations.python]` Resolves `pythonPath` to `$VIRTUAL_ENV/bin/python` when `VIRTUAL_ENV` is neither `vim.NIL` nor empty, falling back to `/usr/bin/python`.
- `[dap.lua:dap.configurations.typescript]` Aliases the exact `dap.configurations.javascript` table reference.
- `[lsp.lua:vim.lsp.config]` Guards native LSP setup behind `if vim.lsp.config then` for Neovim 0.11+ compatibility and forces Ruff `client.server_capabilities.hoverProvider = false` in `on_attach`.
- `[lsp.lua:vim.lsp.completion.enable]` Enables built-in completion only when `client:supports_method('textDocument/completion')` is true.

## Side Effects
- `[init.lua:vim.opt.number]` and `[init.lua:vim.keymap.set]` Mutate global Neovim options and global Insert/Normal-mode keymaps.
- `[init.lua:navigate]` Switches active Neovim windows via `wincmd` and spawns external `tmux select-pane` processes via `vim.fn.system` at split edges inside Tmux.
- `[init.lua:CheckExternalChanges]` Creates/clears augroup `CheckExternalChanges` and executes `checktime`, triggering file reload checks on focus/buffer/idle events.
- `[init.lua:dofile]` Executes `<stdpath('config')>/lsp.lua` and `<stdpath('config')>/dap.lua` at startup when readable.
- `[catppuccin.lua:vim.cmd]` Modifies `runtimepath` via `packadd catppuccin-nvim` and applies global `catppuccin-mocha` highlights.
- `[dap.lua:dapui.setup]` and `[dap.lua:dap.adapters.python]` Mutate global `dap.adapters`/`dap.configurations`, register lifecycle listeners opening/closing DAP UI panels, spawn external debug adapters (`python`, `codelldb`, `node`), and trigger interactive UI prompts (`vim.ui.input`, `vim.fn.input`).
- `[lsp.lua:vim.lsp.enable]` Globally enables 11 language servers that auto-start external LSP processes for matching filetypes; `[lsp.lua:vim.lsp.config]` mutates Ruff client capabilities.
- `[lsp.lua:UserLspConfig]` Registers buffer-local keymaps, enables autotriggered LSP completion, and attaches a `BufWritePre` autocmd that synchronously modifies/formats buffers via `vim.lsp.buf.format({ async = false })` before saving.

## Verification
- Run: `nix build .#checks.x86_64-linux.luacheck --no-link`
- Full suite: `nix flake check`
