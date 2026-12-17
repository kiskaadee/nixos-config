# ❄️ Declarative NixOS Workstation Configuration

Declarative, reproducible NixOS and Home Manager configuration using Nix Flakes for the `laptop` (Intel mobile) and `desktop` (AMD Ryzen 7 255 / Radeon 780M + LVM) `x86_64-linux` workstations (`kiskaadee`), powered by the Niri scrollable-tiling compositor and DankMaterialShell (`dux-shell`).

> [!NOTE]
> Looking for detailed architectural contracts, flake input/check wiring, module placement rules, global invariants, or runtime side effects? See **[`architecture.md`](architecture.md)** (and [`AGENTS.md`](AGENTS.md) for AI agent rules).

---

## 🏗️ High-Level Overview

`flake.nix` acts as the single composition root, wiring external flake inputs into privileged NixOS system layers (`system/` and `system/hosts/desktop/`), unprivileged Home Manager user configurations (`home/`), sandboxed static-analysis checks (`checks.x86_64-linux`), and a local lint `devShell`.

```mermaid
graph TD
    FLAKE["flake.nix (Composition Root)"]
    FLAKE --> LAPTOP["nixosConfigurations.laptop"]
    FLAKE --> DESKTOP["nixosConfigurations.desktop"]
    FLAKE --> CHECKS["checks.x86_64-linux (8 checks)"]
    FLAKE --> DEVSHELL["devShells.x86_64-linux.default"]

    LAPTOP --> SYS["system/ (NixOS Root Layer)"]
    DESKTOP --> DESKHOST["system/hosts/desktop/"]
    DESKHOST --> SYS

    LAPTOP --> HOME["home/ (Home Manager User Layer)"]
    DESKTOP --> HOME

    HOME --> HCFG["home/config/ (Dotfiles & nvim Lua)"]
    HOME --> HSCR["home/scripts/ (CLI utilities)"]
    HOME --> HSH["home/shell/ (Bash helpers)"]
```

### Repository Navigation

*   [flake.nix](flake.nix) — Flake composition root defining inputs, host targets (`laptop`, `desktop`), 8 sandbox checks, and default `devShell`.
*   [architecture.md](architecture.md) — Canonical system topology, flake contracts, layer responsibilities, invariants, side effects, and placement rules.
*   [AGENTS.md](AGENTS.md) — Agent constitution, safety boundaries ("Build, Never Switch"), risk tiers, and validation matrix.
*   [system/](system/README.md) — Privileged NixOS modules (`laptop` entrypoint in [system/default.nix](system/default.nix)):
    *   [system/core.nix](system/core.nix) — Bootloader (`systemd-boot`), NetworkManager + trusted-Wi-Fi dynamic firewall, OpenSSH, `nix-ld`, `zramSwap`, `earlyoom`, `clamav` updater, user `kiskaadee`.
    *   [system/hardware.nix](system/hardware.nix) — PipeWire audio, power profiles, Bluetooth, CUPS/Epson printing, Avahi mDNS, SANE scanning, Docker.
    *   [system/desktop.nix](system/desktop.nix) — Niri compositor, DankMaterialShell (`dux-shell`), `dank-greeter`, `dank-calendar`, `greetd`, system fonts, Wayland session flags.
    *   [system/hardware-configuration.nix](system/hardware-configuration.nix) — Generated hardware scan for `laptop` (Intel microcode & UUID mounts).
    *   [system/hosts/desktop/](system/hosts/desktop/README.md) — Desktop host entrypoint (`default.nix` & `hardware-configuration.nix` for AMD Radeon 780M + LVM).
*   [home/](home/README.md) — Home Manager user-space layer (`kiskaadee`, entrypoint in [home/default.nix](home/default.nix)):
    *   [home/desktop.nix](home/desktop.nix) — GUI applications (Zen Browser, Firefox, VS Code, Zed, Antigravity IDE/App, OpenCode Desktop), Wayland capture tools, DankSearch, Niri/Zed/Antigravity dotfiles.
    *   [home/dev.nix](home/dev.nix) — Neovim (Lua + native 0.11 LSP & `nvim-dap`), Rust/Python/Node toolchains, AI coding agents (`bubblewrap`-isolated), custom CLI derivations, SOPS/age/`rbw`, and `corazoncp-drive-sync` user timer.
    *   [home/shell.nix](home/shell.nix) — Bash, Git/Delta, `gh`, `direnv`, SSH client profiles, Tmux, Starship, Fastfetch, and packaged CLI utilities.
    *   [home/config/](home/config/README.md) — Static dotfiles (Alacritty, Antigravity IDE, Fastfetch, Niri, Starship, Tmux, Zed) and [Neovim Lua](home/config/nvim/README.md).
    *   [home/scripts/](home/scripts/README.md) — Standalone Python and Bash user utilities.
    *   [home/shell/](home/shell/README.md) — Modular Bash helper scripts inlined into `.bashrc`.
*   [scripts/](scripts/README.md) — Repository verification runner ([scripts/test](scripts/test)) running ShellCheck, Luacheck, Ruff, Pyright, and `nix flake check -L`.
*   [docs/](docs/) — Human operational runbooks and reference manuals.

---

## 🛠️ Key Utilities & Shell Automation

### 1. Wayland Screen Recording (`record`)
*   **Script:** [home/scripts/record.sh](home/scripts/record.sh) (packaged in [home/desktop.nix](home/desktop.nix))
*   **Usage:** `record [area | window | output | screen] [audio]`
*   **Details:** Uses `wf-recorder` with `slurp` region/window selection, `niri msg` focused-output detection, and optional PipeWire/WirePlumber sink loopback audio capture. Invoking `record` while active gracefully toggles recording off.

### 2. Repository Bundler (`bundle-project`)
*   **Script:** [home/scripts/bundle_project.py](home/scripts/bundle_project.py) (packaged in [home/desktop.nix](home/desktop.nix))
*   **Usage:** `bundle-project [target_dir] [-o output_file]`
*   **Details:** Compresses a directory tree (`eza --tree`) and its UTF-8 text file contents into a single Markdown-headed bundle (default `output.txt`), skipping `.git` and binary files.

### 3. Persistent Tmux Workspace Switcher (`tmux-sessionizer` / `ts`)
*   **Script:** [home/scripts/tmux-sessionizer.sh](home/scripts/tmux-sessionizer.sh) (hermetically packaged in [home/shell.nix](home/shell.nix), aliased to `ts`)
*   **Usage:** `ts [query | path]`
*   **Details:** Launches an `fzf` workspace picker when called with no arguments, or resolves an existing directory, session name, basename, or unique substring to attach/switch persistent Tmux sessions cleanly.

### 4. Offline Audio Transcription (`transcribe`)
*   **Script:** [home/scripts/transcribe.sh](home/scripts/transcribe.sh) (hermetically packaged in [home/shell.nix](home/shell.nix))
*   **Usage:** `transcribe [-c] [-s] [-m model] [-l lang] <audio-file...>`
*   **Details:** Normalizes audio with `ffmpeg` to 16kHz mono WAV and runs local `whisper-cpp` transcription with optional Wayland clipboard copy (`-c`) and `.txt` export (`-s`).

### 5. GitHub Token Inspector (`gh-check-token`)
*   **Script:** [home/scripts/gh-check-token.sh](home/scripts/gh-check-token.sh) (hermetically packaged in [home/shell.nix](home/shell.nix))
*   **Usage:** `gh-check-token [-k dot.key] [-f path] [TOKEN]`
*   **Details:** Checks GitHub PAT validity, OAuth scopes, expiration, and rate limit via `api.github.com/user` without exposing tokens in `ps`. Defaults to `github.gh_repo_token` in `~/Config/secrets.yaml`, or reads stdin / `GH_TOKEN` / `GITHUB_TOKEN`.

### 6. Repository Provisioning CLI (`new-repo`)
*   **Source:** Packaged hermetically in [home/shell.nix](home/shell.nix) from flake input `inputs.new-repo` (`github:kiskaadee/new-repo`).
*   **Details:** Scaffolds and initializes repositories declaratively outside of `home/shell/git.sh`.

### 7. Git Helpers ([home/shell/git.sh](home/shell/git.sh))
*   `gitignore <pattern> [pattern...]` — Appends deduplicated ignore patterns to the repository root `.gitignore` (does not commit or push).
*   `gacp <message>` — Stages all changes (`git add -A`), commits with `<message>`, and pushes the active branch to `origin`.
*   `gwt [branch|query|-|@]` — Jumps between active Git worktrees with Bash Tab-completion, exact branch / unique folder basename matching, `@` (primary worktree), `-` (`cd -`), and an `fzf` picker with live `git status` and recent commit previews.

### 8. Todo.txt & Tuxedo Helper ([home/shell/todo.sh](home/shell/todo.sh))
*   `todo` — Launches the interactive `tuxedo` TUI for `./todo.txt` (or passes through `todo add`, `todo do`, etc.).
*   `todo n [N]` / `todo next [N]` — Shows the top `N` active priority tasks (default `1`).
*   `todo dn` / `todo do-next` — Completes the highest-priority active task.
*   `todo ls|lsp|...` — Pipes listings through `_todo_color` for ANSI syntax highlighting.

---

## 🔒 Secrets Management (`sops` + `age`)

Workstation credentials ([secrets.yaml](secrets.yaml), [.sops.yaml](.sops.yaml)) are encrypted with `sops` and `age`. Plaintext secrets are never committed to Git, and `sops-nix` is intentionally omitted on the workstation in favor of on-demand, process-scoped in-memory decryption via shell wrappers.

See the [Secrets Management Guide](docs/secrets.md) for wrapper behavior and `age` key backup/restore.

---

## 🚀 Quick Start, Verification & Deployment

### 1. Clone & Fresh Setup
For bare-metal installation and recovery steps, follow [Getting Started: Fresh Installation & Recovery](docs/getting-started.md).

```bash
git clone https://github.com/kiskaadee/nixos-config.git ~/Config
cd ~/Config
```

### 2. Validate & Dry-Build
Verify all 8 flake checks (`shellcheck`, `luacheck`, `ruff-lint`, `ruff-format`, `pyright`, `host-contracts`, `tmux-conf`, `niri-kdl`) and dry-build target hosts without altering the running system:

```bash
# Run all local linters + `nix flake check -L` (shell alias: `check`)
./scripts/test

# Or run flake checks directly
nix flake check

# Dry-build workstation targets (no system mutation)
nix build .#nixosConfigurations.laptop.config.system.build.toplevel --no-link
nix build .#nixosConfigurations.desktop.config.system.build.toplevel --no-link
```

### 3. Apply Configuration
Switch to a new generation on the target workstation (`nix-switch` alias automatically uses `$(hostname)`):

```bash
# Laptop host
sudo nixos-rebuild switch --flake ~/Config#laptop

# Desktop host
sudo nixos-rebuild switch --flake ~/Config#desktop
```

---

## 📚 Documentation Index

### Operations & Guides
*   [Getting Started: Fresh Installation & Recovery](docs/getting-started.md) — Bare-metal install, partitioning reference, hardware scan, and desktop bootstrap.
*   [Adding Software](docs/adding-software.md) — Package placement decision tree, `home.packages` vs `programs.<name>`, and unfree packages.
*   [Configuration Workflow](docs/configuration.md) — Day-to-day editing, dry-build validation, testing, and dotfiles management.
*   [System Lifecycle & Rebuilds](docs/system-lifecycle.md) — Rebuild pipeline, generations, bootloader rollback, and garbage collection.
*   [Desktop Environment (Niri + DMS)](docs/desktop.md) — Compositor stack, declarative vs runtime state boundary, and shortcut reference.
*   [Secrets Management (SOPS + age)](docs/secrets.md) — On-demand operator decryption, agent secret isolation, and `age` key recovery.
*   [Networking & Remote Access](docs/networking.md) — NetworkManager, trusted-Wi-Fi firewall, OpenSSH, and client profiles.

### Reference Manuals
*   [Interactive Shell Environment](docs/reference/shell.md) — Bash configuration, Starship prompt, and modular shell scripts.
*   [Tmux Terminal Multiplexer](docs/reference/tmux.md) — Sessionizer workflows, layouts, and navigation keybindings.
*   [Neovim Editor Architecture](docs/reference/neovim.md) — Neovim Lua configuration, native LSPs, treesitter, and debugging.
*   [Antigravity AI Agent Setup](docs/reference/antigravity.md) — Constitution, change protocols, and tooling integration.
