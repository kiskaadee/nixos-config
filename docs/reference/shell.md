# 🐚 Shell & CLI Environment Reference

This document catalogs the interactive Bash shell configuration, Starship prompt integration, and custom helper scripts managed in [`home/shell.nix`](../../home/shell.nix) and [`home/shell/`](../../home/shell/README.md).

---

## 1. Shell Configuration Architecture

The shell environment is split between declarative Home Manager configuration and inlined Bash helper modules:
- **[`home/shell.nix`](../../home/shell.nix)**: Core Home Manager Bash module, shell aliases, `git` / `delta` / `gh` / `direnv` / `ssh` / `zoxide` / `fzf` / `eza` / `bat` / `tmux` / `starship` / `fastfetch` settings, and packaged CLI utilities (`tmux-sessionizer`, `new-repo`, `transcribe`, `cf-ddns`, `gh-check-token`).
- **[`home/shell/`](../../home/shell/README.md)**: 8 modular Bash scripts inlined directly into `~/.bashrc`:
  - `git.sh`: Git workflow helpers (`gitignore`, `gacp`, and `gwt` worktree jumper with Bash Tab-completion).
  - `interactive.sh`: Readline word-deletion bindings, interactive `fastfetch` greeting, and the `nix()` wrapper (`-L` on `nix flake check` + GitHub token injection).
  - `jump.sh`: Yazi `fm` wrapper and `fzf`-based directory jump helpers.
  - `pdf.sh`: `pdf_dc` PDF decryption helper via `qpdf`.
  - `quicklinks.sh`: `quicklinks` interactive `bat` + `fzf` command launcher backed by `~/.quicklinks`.
  - `secrets.sh`: On-demand SOPS wrappers (`gh-token`, `flarectl`, `hostinger`, `_get_nix_gh_token`).
  - `todo.sh`: `todo` wrapper around `tuxedo` with priority sorting and ANSI colorized listings.
  - `wayland.sh`: `wlc` command output tee + Wayland clipboard capture helper.

---

## 2. Shell Aliases, Functions & Shortcuts

### System, Navigation & Utilities (`home/shell.nix`)
| Alias | Target Command | Purpose |
| :--- | :--- | :--- |
| `reload` | `exec $SHELL` | Restart the interactive shell session. |
| `ts` | `tmux-sessionizer` | Attach or switch persistent Tmux workspaces. |
| `check` | `~/Config/scripts/test` | Run local linters and `nix flake check -L`. |
| `nfc` | `nix flake check -L` | Run Nix flake checks with live build logs. |
| `ff` | `fastfetch --logo none` | Print system info summary without ASCII logo. |
| `p3` | `python3` | Python 3 shorthand. |
| `nix-switch` | `sudo nixos-rebuild switch --flake ~/Config#$(hostname)` | Activate NixOS configuration for the current host. |
| `v` | `nvim` | Open Neovim. |
| `ql` | `quicklinks` | Launch interactive `~/.quicklinks` runner. |
| `zi` | `zoxide query -i --preview 'eza --tree --level 2 --color=always {}'` | Interactive `zoxide` directory picker with tree preview. |
| `sys` / `wifi` / `lock` | `dgop` / `nmtui` / `hyprlock` | System monitor, NetworkManager TUI, screen lock. |

*Note: `eza` Bash integration provides `ls`, `ll`, `la`, `lt`, etc. with `--group-directories-first --header --icons`; `zoxide` replaces interactive `cd` via `--cmd cd`.*

### Git & Workflows (`home/shell.nix` & `home/shell/git.sh`)
| Alias / Function | Target / Behavior | Purpose |
| :--- | :--- | :--- |
| `gs` / `ga` / `gc` / `gp` / `gpl` | `git status` / `add` / `commit -m` / `push` / `pull` | Core Git shortcuts. |
| `gst` / `gsp` / `gfo` / `gcheck` | `git stash` / `stash && pull` / `fetch origin` / `checkout` | Branch and sync shortcuts. |
| `gadc` | `git add -A && git diff --staged \| wl-copy` | Stage all and copy staged diff to clipboard. |
| `ght` | `gh-token` | Copy SOPS-decrypted GitHub token to clipboard. |
| `gitignore <pattern...>` | Appends deduplicated patterns to repo root `.gitignore` | Quick `.gitignore` updates (`git.sh`). |
| `gacp <message>` | `git add -A`, `git commit -m`, `git push origin <branch>` | Stage, commit, and push active branch (`git.sh`). |
| `gwt [branch\|query\|-\|@]` | Jump between Git worktrees with Tab-completion & `fzf` preview | Fast worktree navigation (`git.sh`). |

### Operator CLI Secret Wrappers (`home/shell/secrets.sh`)
| Command / Function | Behavior / Injected Variables | Source Secret Key (`~/Config/secrets.yaml`) |
| :--- | :--- | :--- |
| `gh-token` (`ght`) | Copies token via `wl-copy -n --sensitive` | `["github"]["gh_repo_token"]` |
| `flarectl` | Injects `CF_API_TOKEN`, `CF_ACCOUNT_ID` into child process | `["cloudflare"]["api_token"]`, `["cloudflare"]["account_id"]` |
| `hostinger` | Injects `HOSTINGER_API_TOKEN` into child process | `["hostinger"]["api_token"]` |
| `_get_nix_gh_token` | Decrypts token injected into `NIX_CONFIG` by `nix()` wrapper | `["github"]["gh_repo_token"]` |

*Note: Environment variables for `flarectl` and `hostinger` are set exclusively for the child process lifecycle and do not persist in your interactive shell.*

### Directory Navigation Jumps (`home/shell/jump.sh`)
| 2-Letter | Word Alias | Target Directory | Description |
| :--- | :--- | :--- | :--- |
| `br` | `brain` | `~/Brain` | Second brain knowledge base. |
| `cf` | `conf` / `cfg` | `~/Config` | Declarative NixOS configuration. |
| `dc` | `doc` / `docs` | `~/Documents` | Personal documents. |
| `dl` | `dl` | `~/Downloads` | Downloads folder. |
| `pc` | `pic` / `pict` | `~/Pictures` | Wallpapers, images, screenshots. |
| `pj` | `pj` / `prj` | `~/Projects` | Local workspace for project repositories (depth 3). |

Additional `jump.sh` helpers: `fm` (Yazi with sticky exit `cd`), `jump`, `jump_search` (`rg` content search), `edit_dir` (`nvim` in `~/Projects`), and `copy_dir` (`wl-copy`).

---

## 3. Modular Shell Scripts (`home/shell/`)

All files under `home/shell/` are concatenated directly into `~/.bashrc` via `programs.bash.bashrcExtra` in [`home/shell.nix`](../../home/shell.nix):

```nix
bashrcExtra = ''
  ...
  ${builtins.readFile ./shell/wayland.sh}
  ${builtins.readFile ./shell/git.sh}
  ...
'';
```

### Adding a New Shell Extension
To add new Bash functions or helpers:
1. Create a new `.sh` file under `home/shell/<topic>.sh` (with `# shellcheck shell=bash`).
2. Add `${builtins.readFile ./shell/<topic>.sh}` to `programs.bash.bashrcExtra` in [`home/shell.nix`](../../home/shell.nix).
3. Validate with `nix flake check` (which runs `shellcheck -s bash` across all `*.sh` files), dry-build, and rebuild.
