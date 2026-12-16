# System Architecture: Declarative Workstations

## Core Principles

This repository manages a purely declarative NixOS and Home Manager flake configuration for the `laptop` (Intel mobile workstation) and `desktop` (AMD Ryzen 7 255 / Radeon 780M + LVM) `x86_64-linux` workstations for user `kiskaadee`.

1. **Declarative System State vs. Mutable Runtime State**: Reproducibility in this repository means **reproducible declared system state**, not necessarily byte-for-byte reproducible runtime/user state. Each workstation is **declaratively reproducible, with an explicitly documented desktop bootstrap state**. Dynamic runtime state (SSH host private keys, machine-id, DMS runtime settings and monitor layouts, browser profiles, caches, and Docker volumes) lives outside the declarative boundary. A runtime-mutated file must never be converted into a Home Manager-managed file merely because it is important or because tracking it in Git would appear to improve reproducibility.
2. **Domain-Driven Cohesion**: Shared configuration is organized by functional domain (`core`, `hardware`, `desktop`, `dev`, `shell`) with minimal host-specific composition under `system/hosts/`.
3. **Privilege Boundary Separation**:
   - **`system/` (Root/NixOS)**: Governs hardware, kernel, bootloader, base OS daemons, firewall rules, and system-level compositor enablement.
   - **`home/` (User/Home Manager)**: Governs user dotfiles, application settings, toolchains, and desktop keybindings inside `/home/kiskaadee`.
4. **Workstation Scope Boundary**: This repository is scoped strictly to workstation declarations. External production server daemons, edge proxies, and standalone hosted workload stacks must not be introduced into this configuration.
5. **Workstation Remote Access ≠ Server Infrastructure**: Local system daemons (such as the OpenSSH server) are legitimate workstation facilities for LAN access, remote editor attachments, and file transfers. They do not constitute production server infrastructure.

---

## Topology & Directory Structure

```text
Config/
├── flake.nix                   # Flake inputs, checks, devShell, and composition root (laptop, desktop)
├── flake.lock                  # Pinned dependency revisions
├── .sops.yaml                  # SOPS age recipient rules (*laptop, *anne)
├── secrets.yaml                # Encrypted workstation operator secrets
├── anne-secrets.yaml           # Multi-recipient encrypted agent secrets
│
├── system/                     # NixOS system-level configuration (root / privileged)
│   ├── default.nix             # Laptop system composition entrypoint
│   ├── hardware-configuration.nix # Laptop generated hardware scan (Intel, UUID mounts)
│   ├── core.nix                # Base OS: boot, NetworkManager + trusted-Wi-Fi firewall, OpenSSH, nix-ld, zramSwap, earlyoom, clamav updater
│   ├── hardware.nix            # Machine services & peripherals: PipeWire, power, Bluetooth, printing, Avahi, SANE, Docker
│   ├── desktop.nix             # Desktop stack: Niri, dux-shell (DMS), dank-greeter, dank-calendar, greetd, fonts
│   └── hosts/                  # Host-specific NixOS entrypoints beyond default laptop
│       └── desktop/
│           ├── default.nix     # Desktop entrypoint (hostName = "desktop", AMD Radeon 780M graphics)
│           └── hardware-configuration.nix # Desktop generated hardware scan (AMD/LVM mounts)
│
├── home/                       # Home Manager user-level configuration (kiskaadee)
│   ├── default.nix             # User session entrypoint (paths, state version)
│   ├── desktop.nix             # Graphical apps (Zen, Firefox, VS Code, Zed, Antigravity, OpenCode), Wayland tools, DankSearch, Niri/Zed/Antigravity dotfiles
│   ├── dev.nix                 # Neovim (Lua + native LSP/DAP), toolchains, AI agents (bubblewrap), custom derivations, SOPS/age CLI, corazoncp-drive-sync timer
│   ├── shell.nix               # Bash, Git/Delta, gh, direnv, SSH client profiles, Tmux, Starship, Fastfetch, packaged CLI wrappers
│   ├── config/                 # Managed application dotfiles (alacritty, antigravity-ide, fastfetch, niri, nvim, starship.toml, tmux.conf, zed)
│   ├── scripts/                # Standalone helper scripts (bundle_project.py, cf-ddns.sh, gh-check-token.sh, record.sh, tmux-sessionizer.sh, transcribe.sh)
│   └── shell/                  # Modular bash source scripts (git, interactive, jump, pdf, quicklinks, secrets, todo, wayland)
│
├── scripts/
│   └── test                    # Unified local QA runner (ShellCheck, Luacheck, Ruff, Pyright, nix flake check -L)
│
└── docs/                       # Operational workflows and maintenance runbooks
```

---

## Composition Architecture

`flake.nix` serves as the sole composition root, wiring external flake inputs into privileged NixOS hosts, unprivileged Home Manager profiles, sandboxed static-analysis checks, and a local development shell:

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

---

## Flake Interface, Checks & DevShell Contract

### Inputs (`flake.nix:inputs`)
- `nixpkgs`: `nixos-unstable` channel zstd tarball.
- 8 flake inputs pinned via `inputs.nixpkgs.follows = "nixpkgs"`: `home-manager`, `dms`, `dgop`, `dank-greeter`, `dankcalendar`, `danksearch`, `zen-browser`, `antigravity`.
- 1 non-flake source input (`flake = false`, passed downstream via `@inputs`): `new-repo` (`github:kiskaadee/new-repo`).

### Host Outputs (`flake.nix:outputs.nixosConfigurations`)
- `laptop` and `desktop` are composed via the shared `mkWorkstation` helper targeting `x86_64-linux` with `specialArgs = { inherit inputs; }`, external NixOS modules `dank-greeter` and `dankcalendar`, and Home Manager (`useGlobalPkgs = true`, `useUserPackages = true`, `backupFileExtension = "backup"`, `overwriteBackup = true`) importing `./home` and `inputs.danksearch.homeModules.default`.
- They differ in root system module (`./system` vs `./system/hosts/desktop`) and `home-manager.extraSpecialArgs.hostName` (`"laptop"` vs `"desktop"`).

### Static Checks & DevShell (`flake.nix:outputs.checks` & `devShells`)
- `checks.x86_64-linux` runs 8 sandbox derivations validating `${self}`: `shellcheck` (`*.sh` and `scripts/test`, `-s bash`), `luacheck` (`home/config/nvim --globals vim`), `ruff-lint`, `ruff-format`, `pyright`, `host-contracts` (`laptop` vs `desktop` SSH/Git/GPU/LVM invariants), `tmux-conf` (isolated `tmux source-file` binding/option check), and `niri-kdl` (`niri validate`).
- `devShells.x86_64-linux.default` provides `shellcheck`, `luaPackages.luacheck`, `ruff`, and `pyright`.
- [`scripts/test`](scripts/test) orchestrates ShellCheck, Luacheck, Ruff (`check --no-cache` and `format --check`), Pyright, and `nix flake check -L` locally with `set -euo pipefail`.

---

## Layer Responsibilities

### 1. `flake.nix`
- **Role**: Sole public composition root declaring external flake inputs and wiring `system/` and `home/` into `laptop` and `desktop` host targets alongside sandbox checks.
- **Rule**: Contains only inputs, check/devShell definitions, and host output wiring. No inline user packages or machine-specific service options.

### 2. `system/` (Machine Privileged Layer)
- **Role**: Contains all machine-level declarations requiring root privileges, serving directly as the `laptop` entrypoint (`system/default.nix`) and supplying shared modules reused by `system/hosts/desktop/`.
- **Components**:
  - `hardware-configuration.nix`: Laptop generated hardware parameters (Intel microcode, UUID mounts; managed by `nixos-generate-config`).
  - `core.nix`: Bootloader (`systemd-boot`), NetworkManager + `nixos-fw-home` dynamic firewall for trusted SSID `VICTORIA`, time zone (`America/Bogota`), locale (`en_US.UTF-8`), main user account (`kiskaadee`), dynamic binary support (`nix-ld`), `zramSwap`, `earlyoom`, `clamav.updater`, workstation OpenSSH (`PermitRootLogin = "no"`), and system administrative tools (`rclone`, `sops`, `age`, printing/scanning GUIs).
  - `hardware.nix`: Machine services & peripherals (`power-profiles-daemon`, `upower`, `brightnessctl`), PipeWire audio, Bluetooth/Blueman, Epson/Gutenprint CUPS printing, Avahi mDNS (`openFirewall = true`), SANE (`epsonscan2` with non-free plugins, `sane-airscan`), and Docker runtime.
  - `desktop.nix`: Niri window manager enablement, `dux-shell` (`inputs.dms` systemd daemon), `dms-greeter`, `dank-calendar`, `greetd` with GNOME Keyring PAM unlock, system fonts (`Inter`, `Fira Code`, `JetBrains Mono`, `Roboto Mono`), and Wayland/Qt session variables (`NIXOS_OZONE_WL = "1"`, `QT_QPA_PLATFORMTHEME = "xdgdesktopportal"`).
  - `hosts/desktop/`: Desktop NixOS entrypoint (`default.nix` setting `networking.hostName = "desktop"` and enabling 32/64-bit `hardware.graphics` for AMD Radeon 780M) plus generated LVM/AMD `hardware-configuration.nix`.

### 3. `home/` (User-Space Interactive Layer)
- **Role**: Contains all unprivileged user-space declarations and dotfiles managed by Home Manager for `kiskaadee`.
- **Components**:
  - `default.nix`: Root user environment declaration (`kiskaadee`, `/home/kiskaadee`, `home.stateVersion = "26.05"`, session search paths `~/.cargo/bin` and `~/.local/bin`).
  - `desktop.nix`: Graphical productivity tools (Zen Browser, Firefox, VS Code, Zed, Antigravity GUI/IDE, `opencode-desktop`, AnyDesk, Obsidian, Okular, Inkscape, LibreOffice, Nautilus, Yazi, MPV, GIMP), Wayland screen capture/clipboard utilities (`bundle-project`, `record`), Alacritty, `niri-session` user target, DankSearch (`127.0.0.1:43654`), and declarative dotfiles for Niri, Zed, and Antigravity IDE.
  - `dev.nix`: Neovim editor configuration (`init.lua`, `catppuccin.lua`, Tree-sitter, native 0.11+ `lsp.lua`, `dap.lua` with `nvim-dap` / `nvim-dap-ui`), toolchains (Rust, Python, Node), AI coding agents + `bubblewrap` sandboxing, custom prebuilt `x86_64-linux` derivations (`symposium`, `hostinger-cli`, `gitea-cli`/`gt`, `vite-plus`/`vp`), LSPs/linters, cloud/DB/network CLIs, operator secrets tooling (`rbw`, `sops`, `age`), and the `corazoncp-drive-sync` 15-minute systemd user timer.
  - `shell.nix`: Accepts `hostName` (`"laptop"` default), packages `tmux-sessionizer`, `new-repo`, `transcribe`, `cf-ddns`, and `gh-check-token`, and configures Bash (aliases + 8 inlined `./shell/*.sh` helpers), Git/Delta, `gh`, `direnv`, host-conditional SSH client profiles, `zoxide`, `fzf`, `eza`, `tealdeer`, `bat`, Tmux, Starship, and Fastfetch.

---

## Placement Guide: Where Things Belong

| Concern | Target Location | Placement Rule |
| :--- | :--- | :--- |
| **External Dependencies** | [`flake.nix`](flake.nix) | Flake inputs only; pin `inputs.nixpkgs.follows = "nixpkgs"` where applicable. |
| **Kernel / Disks / Firmware** | `system/hardware-configuration.nix` / `system/hosts/<host>/hardware-configuration.nix` | Generated hardware scans. Do not manually restructure. |
| **Host-Specific Overrides** | [`system/hosts/`](system/hosts/README.md) | Host identity (`networking.hostName`), host GPU/hardware flags composing shared `system/` modules (`system/default.nix` for `laptop`, `system/hosts/<host>/` for others). |
| **Root OS / User Groups / Boot** | [`system/core.nix`](system/core.nix) | Bootloader, users, locale, firewall, `nix-ld`, `zramSwap`, `earlyoom`, SSH daemon. |
| **Machine Services & Peripherals** | [`system/hardware.nix`](system/hardware.nix) | Audio, power profiles, battery, Bluetooth, printing, scanning, Docker. |
| **System Compositor & Greeter** | [`system/desktop.nix`](system/desktop.nix) | Niri enablement, `greetd`, `dux-shell` (DMS), `dank-calendar`, system fonts. |
| **GUI Apps & Wayland Utilities** | [`home/desktop.nix`](home/desktop.nix) | Browsers, Zed, Alacritty, clipboard, screen capture tools, DankSearch. |
| **Compilers, LSPs & Editors** | [`home/dev.nix`](home/dev.nix) | Neovim, toolchains, language servers, AI CLIs, developer utilities, `sops`/`age`/`rbw`. |
| **Shell, Aliases & Multiplexer** | [`home/shell.nix`](home/shell.nix) | Bash, Tmux, Starship, Fastfetch, Git, Direnv, SSH client config. |
| **Static Application Dotfiles** | [`home/config/`](home/config/README.md) | Application configs linked into `$HOME` / `$HOME/.config/`. |
| **Standalone Scripts** | [`home/scripts/`](home/scripts/README.md) | Executable user utility scripts. |
| **Modular Shell Helpers** | [`home/shell/`](home/shell/README.md) | Discrete `.sh` files inlined into `.bashrc`. |
| **Repo QA & Verification** | [`scripts/`](scripts/README.md) | Repository-level test and static-analysis runners (`scripts/test`). |
| **Workstation Secrets** | [`secrets.yaml`](secrets.yaml) / [`anne-secrets.yaml`](anne-secrets.yaml) | SOPS-encrypted YAML files decrypted in memory on demand (never plaintext). |

---

## Architectural Invariants

1. **Single `x86_64-linux` Entrypoint Invariant**: `flake.nix` is the sole composition root for `laptop` and `desktop`. Neither `system/` nor `home/` is deployed standalone, and custom prebuilt derivations in `home/dev.nix` are pinned to `x86_64-linux`.
2. **Primary User Coupling Invariant**: Primary user `"kiskaadee"` and `/home/kiskaadee` are coupled across NixOS user creation (`system/core.nix`), `greetd` / `dms-greeter` (`system/desktop.nix`), Home Manager (`home/default.nix`), DankSearch index paths (`home/desktop.nix`), and the `corazoncp-drive-sync` user timer (`home/dev.nix`).
3. **State Compatibility Invariant**: Both `system.stateVersion` (`system/core.nix`) and `home.stateVersion` (`home/default.nix`) are pinned to `"26.05"` and must not be bumped casually.
4. **Static Analysis Gate Invariant**: Every `*.sh` script, Neovim Lua file (`home/config/nvim`), and Python file in the repository must pass ShellCheck (`-s bash`), Luacheck (`--globals vim`), Ruff lint/format, and Pyright (`nix flake check` / `./scripts/test`).
5. **Shared Unfree Enablement Invariant**: `nixpkgs.config.allowUnfree = true` at the NixOS layer (`system/core.nix`) is shared with Home Manager via `home-manager.useGlobalPkgs = true` in `flake.nix`, and is required by non-free hardware/user packages (such as `epsonscan2` with non-free plugins).
6. **Home Manager Backup Overwrite Invariant**: `home-manager.overwriteBackup = true` (`backupFileExtension = "backup"`) is enabled on both hosts so activation can move colliding regular files (such as `~/.ssh/config` after OpenSSH ownership de-symlinking) cleanly.
7. **Host Specialization Invariant**: `hostName` (`"laptop"` vs `"desktop"`) passed via `home-manager.extraSpecialArgs` controls host-scoped SSH client profiles in `home/shell.nix`, mirroring the NixOS host split between `system/` and `system/hosts/desktop/`.
8. **Hardware Configuration Invariant**: `system/hardware-configuration.nix` and `system/hosts/desktop/hardware-configuration.nix` are generated by `nixos-generate-config`. Do not manually alter disk UUIDs, LVM device paths, or module lists without explicit verification.
9. **Context-Driven Package Ownership**:
   - Packages in `system/` are reserved for tools required by NixOS modules, system services, hardware integration, login/session infrastructure, or privileged administration.
   - Packages in `home/` are dedicated to the user's interactive environment, developer toolchains, and desktop applications.

---

## Runtime & Activation Side Effects

- **Host System Activation (`system/`)**: Modifies UEFI NVRAM (`systemd-boot`), mutates live `iptables`/`ip6tables` rules (`nixos-fw-home`) on NetworkManager events for `VICTORIA`, mounts hardware UUID/LVM filesystems, opens SSH (port 22) and Avahi mDNS firewall ports, activates `zramSwap`, and runs privileged daemons (PipeWire, Bluetooth, CUPS, SANE, Docker, EarlyOOM, ClamAV database updater, `greetd`, `dux-shell`, `dank-calendar`).
- **User Environment & Background Services (`home/`)**: Symlinks dotfiles (backing up and overwriting `.backup` conflicts), runs DankSearch on loopback `127.0.0.1:43654`, runs the persistent 15-minute `corazoncp-drive-sync` user timer, auto-updates `tealdeer` caches, and provides interactive CLI utilities performing on-demand SOPS decryption, Whisper model downloads, Wayland screen capture/clipboard writes, and Git/Tmux automation.
- **Verification & Build Store (`flake.nix`, `scripts/test`)**: Realizes linters and sandbox check derivations into the Nix store without mutating repository source files.

---

## Subdirectory Blueprints & Verification

### Subdirectory Contracts
- [`system/README.md`](system/README.md) — Privileged NixOS layer (`core.nix`, `hardware.nix`, `desktop.nix`, laptop `hardware-configuration.nix`).
- [`system/hosts/README.md`](system/hosts/README.md) & [`system/hosts/desktop/README.md`](system/hosts/desktop/README.md) — Host-specific NixOS overrides (`desktop`).
- [`home/README.md`](home/README.md) — Unprivileged Home Manager layer (`desktop.nix`, `dev.nix`, `shell.nix`).
- [`home/config/README.md`](home/config/README.md) & [`home/config/nvim/README.md`](home/config/nvim/README.md) — Application dotfiles and Neovim Lua architecture.
- [`home/scripts/README.md`](home/scripts/README.md) — Standalone Python and Bash user utilities.
- [`home/shell/README.md`](home/shell/README.md) — Modular Bash functions and interactive helpers.
- [`scripts/README.md`](scripts/README.md) — Repository verification runner (`scripts/test`).

### System Verification
```bash
# Run flake sandbox checks
nix flake check

# Run local full QA suite (ShellCheck, Luacheck, Ruff, Pyright, nix flake check -L)
./scripts/test

# Dry-build targets (never switch autonomously)
nix build .#nixosConfigurations.laptop.config.system.build.toplevel --no-link
nix build .#nixosConfigurations.desktop.config.system.build.toplevel --no-link
```
