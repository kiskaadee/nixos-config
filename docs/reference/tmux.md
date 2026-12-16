# 🪟 Terminal Workspaces & Tmux Reference

This reference covers the operational controls, keybindings, and workflows for persistent workspaces and terminal multiplexing on the `laptop` and `desktop` workstations.

---

## 1. Terminal Workflows

| Shortcut | Action | Semantics |
| :--- | :--- | :--- |
| `Mod+Return` | **Alacritty Shell** | Opens a standard shell immediately. Run `ts` inside to attach/switch to persistent tmux workspaces. |

---

## 2. Sessionizer CLI (`ts`)

The `ts` utility (`tmux-sessionizer`) connects directly to persistent tmux workspaces:

```bash
# Interactive fuzzy selector (shows session name and path)
ts

# Open a workspace by name (exact or normalized)
ts config
ts brain
ts bitetrack-api

# Open a workspace by unique substring
ts magnet        # Resolves to MagNetFlix

# Open a workspace by direct filesystem path
ts ~/Config
ts ~/Projects/active/nekoweb
```

### Argument Resolution Order
When an argument is provided (`ts <arg>`), it resolves in this exact order:
1. **Existing directory**: Canonicalizes path via `realpath`.
2. **Exact session name**: Matches normalized session name.
3. **Exact directory basename**: Matches directory name.
4. **Unique substring**: Matches against names and paths.

*Ambiguous matches fail safely with an error and candidate list rather than guessing.*

---

## 3. Workspace Discovery

The sessionizer automatically indexes workspaces from:

- **Explicit Workspaces**:
  - `~/Config`
  - `~/Brain`
- **Git Repositories**:
  - Discovered beneath `~/Projects` (depth 4).

*Any directory passed directly as a path (`ts <path>`) works immediately without needing to be under discovery roots.*

---

## 4. Tmux Behavior & Persistence

- **Outside Tmux**: Running `ts` creates or attaches to the session.
- **Inside Tmux**: Running `ts` switches the active client (`switch-client`) without nesting sessions.
- **Session State**: New sessions start in the workspace folder. Reconnecting to an existing session preserves your current working directory, open files, and terminal buffers.
- **Persistence**: Closing an Alacritty window leaves background jobs and tmux sessions running. Reconnect at any time by running `ts <name>`.

---

## 5. Tmux Controls & Keybindings

- **Prefix Key**: `Ctrl+Space` (`C-Space`)
- **Terminal Capabilities**: TrueColor (`tmux-256color`) with RGB support and extended keys enabled.
- **Mouse Support**: Enabled for scrolling, pane selection, and resizing.

### Smart Neovim / Tmux Navigation (No Prefix Required)
Navigate between Neovim splits and Tmux panes seamlessly using `Alt+Arrows` (freeing `Ctrl+L` for screen clear and `Ctrl+Left/Right` for word jumps):

| Shortcut | Action |
| :--- | :--- |
| `Alt+Left` | Move to left pane / Neovim split. |
| `Alt+Down` | Move to down pane / Neovim split. |
| `Alt+Up` | Move to up pane / Neovim split. |
| `Alt+Right` | Move to right pane / Neovim split. |
| `Alt+Shift+Left` | Switch to previous tmux window. |
| `Alt+Shift+Right` | Switch to next tmux window. |

*(Fallback navigation using prefix: `Ctrl+Space Left/Down/Up/Right`)*

### Pane Management (Prefix: `Ctrl+Space`)
| Shortcut | Action |
| :--- | :--- |
| `Ctrl+Space \|` | Split window horizontally (opens in current working directory). |
| `Ctrl+Space -` | Split window vertically (opens in current working directory). |
| `Ctrl+Space H / J / K / L` | Resize pane left, down, up, right by 5 cells. |
| `Ctrl+Space z` | Toggle full-screen zoom on active pane. |
| `Ctrl+Space x` | Kill active pane. |

### Window Management (Prefix: `Ctrl+Space`)
| Shortcut | Action |
| :--- | :--- |
| `Ctrl+Space c` | Create new window. |
| `Ctrl+Space n` | Next window. |
| `Ctrl+Space p` | Previous window. |
| `Ctrl+Space 1..9` | Switch directly to window index `1..9`. |
| `Ctrl+Space ,` | Rename current window. |
| `Ctrl+Space r` | Reload `~/.config/tmux/tmux.conf`. |

### Copy Mode (Vi-Style)
| Shortcut | Action |
| :--- | :--- |
| `Ctrl+Space Escape` | Enter copy mode. |
| `v` | Begin text selection (in copy mode). |
| `Ctrl+v` | Toggle rectangle / block selection. |
| `y` | Copy selection to Wayland clipboard via `wl-copy` (with OSC 52 fallback over SSH) and exit copy mode. |

---

## 6. Verification Commands

```bash
# Validate flake metadata & checks
nix flake check

# Build workstation configurations without switching
nix build .#nixosConfigurations.laptop.config.system.build.toplevel --no-link
nix build .#nixosConfigurations.desktop.config.system.build.toplevel --no-link
```

*(For architectural background, boundary models, and design principles, see `Brain/records/decisions/terminal-workspace-architecture.md`)*.
