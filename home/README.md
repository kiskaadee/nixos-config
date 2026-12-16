# User-Space Configuration Layer (`home`)

## Overview
Unprivileged Home Manager configuration for user `kiskaadee` (`/home/kiskaadee`). Organizes graphical applications and desktop dotfiles (`desktop.nix`), developer toolchains, custom CLI derivations, Neovim, and scheduled drive sync (`dev.nix`), and interactive Bash, Git/Delta, SSH client profiles, Tmux, and CLI script packaging (`shell.nix`).

## Interface
- `[default.nix:imports]` Home Manager composition entrypoint importing `./desktop.nix`, `./dev.nix`, and `./shell.nix`.
- `[default.nix:home.username]` (`"kiskaadee"`), `[default.nix:home.homeDirectory]` (`"/home/kiskaadee"`), `[default.nix:home.stateVersion]` (`"26.05"`), `[default.nix:programs.home-manager.enable]` (`true`), and `[default.nix:home.sessionPath]` (`$HOME/.cargo/bin`, `$HOME/.local/bin`).
- `[desktop.nix:inputs]` Consumes `inputs.zen-browser` and `inputs.antigravity` (`google-antigravity`, `google-antigravity-ide`); `[desktop.nix:bundleProject]` (`bundle-project`) and `[desktop.nix:recordScript]` (`record`) wrap `./scripts/bundle_project.py` and `./scripts/record.sh` into `[desktop.nix:home.packages]` alongside GUI apps and Wayland capture tools.
- `[desktop.nix:programs.alacritty]` (from `./config/alacritty/alacritty.toml`), `[desktop.nix:programs.firefox]` (WebRender enabled, Pocket/telemetry disabled), `[desktop.nix:programs.vscode]` (`vscodevim.vim`, `gnome-libsecret`), `[desktop.nix:gtk]` (`adwaita-icon-theme`), `[desktop.nix:home.file]` (Zed, Niri, Antigravity IDE configs), `[desktop.nix:systemd.user.targets.niri-session]`, and `[desktop.nix:programs.dsearch]` (DankSearch on `127.0.0.1:43654`).
- `[dev.nix:inputs]` Consumes `inputs.antigravity` (`google-antigravity-cli`); custom derivations `[dev.nix:symposium]` (v0.5.1), `[dev.nix:hostinger-cli]` (v4.1.4), `[dev.nix:gitea-cli]` (v1.0.0), and `[dev.nix:vite-plus]` (v1.9.0); `[dev.nix:home.packages]` installs AI CLIs, Rust/Python/Node toolchains, LSPs, linters, cloud/DB/network CLIs, and secrets tools (`rbw`, `sops`, `age`).
- `[dev.nix:programs.neovim]` Enables Neovim (`defaultEditor = true`, `viAlias = true`, `vimAlias = true`, `./config/nvim/init.lua`, `catppuccin-nvim`, `nvim-treesitter`, `nvim-lspconfig`, `nvim-dap`, `nvim-dap-ui`) with `[dev.nix:home.file]` linking `.config/nvim/lsp.lua` and `.config/nvim/dap.lua`.
- `[dev.nix:systemd.user.services.corazoncp-drive-sync]` / `[dev.nix:systemd.user.timers.corazoncp-drive-sync]` Runs `/home/kiskaadee/Projects/active/corazoncp/drive/sync-drive.sh` 2m after boot and every 15m (`Persistent = true`).
- `[shell.nix:hostName]` Consumes `{ inputs, lib, pkgs, hostName ? "laptop", ... }` and `inputs.new-repo`; wraps `[shell.nix:tmuxSessionizer]`, `[shell.nix:transcribeCli]`, `[shell.nix:cfDdns]`, `[shell.nix:ghCheckToken]`, and `[shell.nix:newRepo]` into `[shell.nix:home.packages]`.
- `[shell.nix:programs.git]` (`kiskaadee`, `nvim`, `main`, `zdiff3`, `pull.rebase`, host-conditional Gitea SSH port 2223 URL rewrite when `hostName != "desktop"`, 17 aliases) + `[shell.nix:programs.delta]`, `[shell.nix:programs.direnv]` (`nix-direnv`), `[shell.nix:programs.gh]`, `[shell.nix:programs.ssh]` (`enableDefaultConfig = false`, host-conditional SSH profiles when `hostName != "desktop"`), `[shell.nix:programs.zoxide]` (`--cmd cd`), `[shell.nix:programs.fzf]`, `[shell.nix:programs.eza]`, `[shell.nix:programs.tealdeer]` (`auto_update = true`), `[shell.nix:programs.bat]`, `[shell.nix:programs.tmux]`, `[shell.nix:programs.starship]`, `[shell.nix:programs.fastfetch]` + `[shell.nix:home.file]`, and `[shell.nix:programs.bash]` (39 aliases + 8 inlined `./shell/*.sh` scripts).
- Subdirectory contracts:
  - `config`: [./config/README.md](./config/README.md) - Static application dotfiles and Neovim Lua configuration ([./config/nvim/README.md](./config/nvim/README.md)).
  - `scripts`: [./scripts/README.md](./scripts/README.md) - Standalone Python and Bash user utilities (`bundle_project.py`, `cf-ddns.sh`, `gh-check-token.sh`, `record.sh`, `tmux-sessionizer.sh`, `transcribe.sh`).
  - `shell`: [./shell/README.md](./shell/README.md) - Modular Bash functions and interactive helpers sourced into `~/.bashrc`.

## Invariants
- `[default.nix:home.username]` Hardcodes user `"kiskaadee"` and `/home/kiskaadee` paths across `[default.nix:home.homeDirectory]`, `[desktop.nix:programs.dsearch]` `index_paths`, and `[dev.nix:systemd.user.services.corazoncp-drive-sync]`; `[default.nix:home.stateVersion]` is pinned to `"26.05"`.
- `[desktop.nix:home.packages]` and `[dev.nix:home.packages]` Require `inputs.zen-browser` and `inputs.antigravity`; `[shell.nix:newRepo]` requires `inputs.new-repo` containing `new_repo.py`.
- `[dev.nix:symposium]`, `[dev.nix:hostinger-cli]`, `[dev.nix:gitea-cli]`, and `[dev.nix:vite-plus]` Are pinned by exact version/SHA-256 hash and restricted to `meta.platforms = [ "x86_64-linux" ]`.
- `[desktop.nix:programs.alacritty]` and `[shell.nix:programs.starship]` Require valid TOML config files under `./config/` at evaluation time; `[desktop.nix:systemd.user.targets.niri-session]` strictly binds to `graphical-session.target` and orders after `graphical-session-pre.target`.
- `[desktop.nix:programs.dsearch]` Binds only to loopback `127.0.0.1:43654` with a `2097152`-byte file limit.
- `[dev.nix:programs.neovim]` Standardizes `nvim` as the default editor across `$EDITOR`, `[shell.nix:programs.git]`, and `[shell.nix:programs.gh]`.
- `[dev.nix:systemd.user.services.corazoncp-drive-sync]` Assumes `/home/kiskaadee/Projects/active/corazoncp/drive/sync-drive.sh` exists outside Nix and runs it under a scoped `PATH`.
- `[shell.nix:programs.git]` Enforces `main` default branch, `pull.rebase = true`, `zdiff3`, and host-conditional Gitea remote rewrite to `ssh://git@gitea.roadtotech.me:2223/` when `hostName != "desktop"`.
- `[shell.nix:programs.ssh]` Sets `enableDefaultConfig = false`, omits `server-local`/`server-remote`/`gitea.roadtotech.me` when `hostName == "desktop"`, and expects `~/.ssh/webos_rsa` (legacy `+ssh-rsa`) and `~/.ssh/id_ed25519` at runtime.
- `[shell.nix:programs.zoxide]` Replaces interactive `cd` via `--cmd cd`; `[shell.nix:programs.bash]` aliases assume host tools/paths (`~/Config/scripts/test`, `~/Config#$(hostname)`, `zeditor`, `dgop`, `nmtui`, `hyprlock`, `wpctl`, `wl-copy`, `quicklinks`, `gh-token`).

## Side Effects
- `[desktop.nix:home.file]`, `[dev.nix:home.file]`, and `[shell.nix:home.file]` Link Nix-store dotfiles into `$HOME` alongside Home Manager-generated program configs.
- `[default.nix:home.sessionPath]` and `[shell.nix:programs.bash]` Mutate user `PATH`, source `hm-session-vars.sh` and `~/.profile`, and execute 8 inlined `./shell/*.sh` scripts plus `direnv`/`zoxide`/`fzf`/`eza`/`starship` hooks on every Bash startup.
- `[desktop.nix:programs.dsearch]` Runs a 4-worker background indexer bound to `127.0.0.1:43654` scanning `/home/kiskaadee`, `/home/kiskaadee/Repos`, and `/home/kiskaadee/Config`; `[desktop.nix:systemd.user.targets.niri-session]` registers a user systemd target.
- `[desktop.nix:programs.vscode]` Integrates with `gnome-libsecret` and enables crash reporting; `[dev.nix:programs.neovim]` sets `$EDITOR=nvim` and `vi`/`vim` aliases.
- `[dev.nix:systemd.user.services.corazoncp-drive-sync]` / `[dev.nix:systemd.user.timers.corazoncp-drive-sync]` Periodically execute background Drive sync with network, filesystem, Git, and desktop notification side effects.
- `[shell.nix:programs.tealdeer]` Auto-downloads `tldr` cache updates over the network.
- `[shell.nix:programs.git]` and `[shell.nix:programs.bash]` Expose mutating/destructive commands (`nuke` hard-resets and cleans untracked files, `acp` stages/commits/pushes, `gcredential` enables plaintext credential store, `nix-switch` invokes `sudo nixos-rebuild switch`, `vol*` mutates PipeWire sink volume/mute via `wpctl`, `dc`/`gadc` write to Wayland clipboard).

## Verification
- Run: `nix flake check`
- Dry-build hosts:
  - `nix build .#nixosConfigurations.laptop.config.system.build.toplevel --no-link`
  - `nix build .#nixosConfigurations.desktop.config.system.build.toplevel --no-link`
