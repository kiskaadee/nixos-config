# 📦 Adding Software: Placement & Packaging Guide

This guide defines the architectural decision tree for introducing new software, packages, or services into the workstation configuration.

---

## 1. Package Placement Decision Tree

When adding a tool or application, follow this priority hierarchy:

```text
Is it a kernel module, hardware driver, or root systemd daemon?
   ├── YES ──> system/core.nix or system/hardware.nix
   └── NO
        │
Is it a GUI application or desktop utility?
   ├── YES ──> home/desktop.nix
   └── NO
        │
Is it a compiler, LSP, language runtime, or dev tool?
   ├── YES ──> home/dev.nix
   └── NO  ──> home/shell.nix (CLI tools, shell integration)
```

---

## 2. Directory Placement Reference

| File | Scope | Examples |
| :--- | :--- | :--- |
| **`system/core.nix`** | Root OS fundamentals | Kernel params, OpenSSH daemon, locale, user definitions, Nix-LD |
| **`system/hardware.nix`** | Hardware daemons & root services | PipeWire, Docker, Bluetooth (`bluez`), Power management (`power-profiles-daemon`, `upower`), CUPS printing |
| **`system/desktop.nix`** | Display server & greeter | Niri compositor enablement, DMS greeter, greetd, system typography/fonts |
| **`home/desktop.nix`** | User graphical applications | Zen Browser, Zed, Obsidian, LibreOffice, GIMP, MPV, grim/slurp, DankSearch |
| **`home/dev.nix`** | Toolchains & development | Rust, Python (`uv`), Node, language servers (`nil`, `rust-analyzer`, etc.), `ripgrep`, `jq`, Antigravity CLI, `sops`/`age` |
| **`home/shell.nix`** | Interactive shell & CLI tools | Bash, Tmux, Git, Starship, Delta, Fastfetch, `fzf`, `bat`, `eza`, `zoxide`, `direnv` |

---

## 3. Package Syntax Styles: When to Use What

### Pattern A: Simple Package List (`home.packages`)
Use when the tool requires no specialized shell wrappers or generated dotfiles:

```nix
# Example in home/desktop.nix or home/shell.nix
home.packages = with pkgs; [
  ripgrep
  htop
  jq
];
```

### Pattern B: Home Manager Program Module (`programs.<name>`)
Use when Home Manager provides an upstream module that configures shell completions, systemd user services, or dotfiles:

```nix
# Example in home/shell.nix
programs.tmux = {
  enable = true;
  shortcut = "a";
  terminal = "tmux-256color";
};
```

*Advantage*: Modules handle initialization scripts, environment variables, and shell aliases automatically.

### Pattern C: Custom Scripts (`pkgs.writeScriptBin` / `pkgs.writeShellApplication`)
Use `pkgs.writeScriptBin` (as in `home/desktop.nix`) or `pkgs.writeShellApplication` (for hermetic PATH-pinned wrappers in `home/shell.nix`) when distributing bespoke scripts or Python tools into the user's `$PATH`:

```nix
# Example in home/desktop.nix
let
  recordScript = pkgs.writeScriptBin "record" (builtins.readFile ./scripts/record.sh);
in
{
  home.packages = [ recordScript ];
}
```

---

## 4. Handling Unfree Software

Unfree packages are enabled globally in `system/core.nix` and shared with Home Manager via `home-manager.useGlobalPkgs = true` in `flake.nix`:

```nix
nixpkgs.config.allowUnfree = true;
```

You do not need to duplicate `allowUnfree` in `home/default.nix` or configure per-package unfree predicate overrides unless isolating builds.

---

## 5. What NOT to Add to this Repository

1. **Production Server Daemons**: Keep external production server stacks, edge proxies, and standalone hosted databases out of this workstation configuration.
2. **Ephemeral Project Dependencies**: Rather than polluting `home/dev.nix` with temporary project dependencies, create a dedicated `flake.nix` or `shell.nix` in that project's directory and use `direnv`.
