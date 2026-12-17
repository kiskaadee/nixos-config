# Modular Shell Helpers (`home/shell`)

## Overview
Modular Bash source scripts loaded into interactive shell sessions by `home/shell.nix`. Provides Git workflow helpers (`git.sh`), interactive readline bindings and `nix` CLI wrapping (`interactive.sh`), fuzzy directory jumping and Yazi cwd syncing (`jump.sh`), PDF decryption (`pdf.sh`), quicklinks launcher (`quicklinks.sh`), SOPS-backed secret wrappers (`secrets.sh`), colorized `tuxedo`/`todo.txt` helpers (`todo.sh`), and Wayland clipboard capture (`wayland.sh`).

## Interface
- `[git.sh:gitignore]` Function `gitignore <pattern> [pattern...]` appending deduplicated ignore patterns to the repository root `.gitignore`.
- `[git.sh:gacp]` Function `gacp <commit-message>` staging all changes, committing, and pushing the active branch to `origin`.
- `[git.sh:gwt]` Function `gwt [branch|query|-|@]` jumping between active Git worktrees (exact branch, unique folder basename, `fzf` fallback with status/log preview, `@` primary worktree, `-` previous dir), backed by `[git.sh:_gwt_entries]` and Bash Tab-completion `[git.sh:_gwt_complete]`.
- `[interactive.sh:bind]` Interactive Bash readline bindings: `\C-w` (`\eb\ed`), `\e[3;5~` (`kill-word`), `\e\x7f` and `\e\b` (`backward-kill-word`).
- `[interactive.sh:nix]` Function `nix [args...]` wrapping `command nix` to inject GitHub `access-tokens` via `NIX_CONFIG` (from `_get_nix_gh_token`) and `-L` on `nix flake check`.
- `[jump.sh:fm]` Function `fm [yazi-args...]` launching `yazi` with `--cwd-file` and syncing the shell working directory on exit.
- `[jump.sh:jump]` / `[jump.sh:jump_search]` / `[jump.sh:edit_dir]` / `[jump.sh:copy_dir]` Fuzzy navigation, content-search navigation (`rg`), Neovim directory opening (`$HOME/Projects`), and Wayland path copying (`wl-copy`), backed by internal helpers `[jump.sh:_fuzzy_select_dir]`, `[jump.sh:_fuzzy_select_dir_preview]`, `[jump.sh:_fuzzy_search_dir]`, `[jump.sh:_jump_to]`, and shell toggle `[jump.sh:JUMP_VERBOSE]`.
- `[jump.sh:brain]` (`br`), `[jump.sh:homelab]` (`hl`), `[jump.sh:conf]` (`cf`, `cfg`), `[jump.sh:doc]` (`dc`, `docs`), `[jump.sh:dl]`, `[jump.sh:pic]` (`pc`, `pict`), `[jump.sh:pj]` (`prj`) Shorthand directory jump wrappers.
- `[pdf.sh:pdf_dc]` Function `pdf_dc <input_file> [password]` decrypting a PDF via `qpdf` to `${input_file%.pdf}_decrypted.pdf`; reads optional `[pdf.sh:PDF_PASSWORD_FILE]` (default `$HOME/.config/pdf_decrypt_password`).
- `[quicklinks.sh:quicklinks]` Function `quicklinks` presenting `$HOME/.quicklinks` (`|`-delimited) via `bat` + `fzf` and evaluating field 3+.
- `[secrets.sh:gh-token]` Decrypts `["github"]["gh_repo_token"]` from `[secrets.sh:CONFIG_SECRETS_FILE]` (default `$HOME/Config/secrets.yaml`) into the Wayland clipboard.
- `[secrets.sh:flarectl]` / `[secrets.sh:hostinger]` CLI wrappers injecting SOPS-decrypted `CF_API_TOKEN`/`CF_ACCOUNT_ID` and `HOSTINGER_API_TOKEN` from `$HOME/Config/secrets.yaml`.
- `[secrets.sh:_get_nix_gh_token]` Internal helper decrypting and caching `["github"]["gh_repo_token"]` from `[secrets.sh:CONFIG_SECRETS_FILE]` (default `$HOME/Config/secrets.yaml`) in `[secrets.sh:__NIX_GH_TOKEN]`.
- `[todo.sh:todo]` Function `todo [subcommand] [args...]` supporting `next|n [N]`, `check-next|do-next|dn`, colorized listings (`ls|list|listall|lsa|listpri|lsp|listproj|lsprj|listcon|lsc`), and pass-through `*` to `tuxedo`, backed by `[todo.sh:_todo_active_tasks]` and `[todo.sh:_todo_color]`.
- `[wayland.sh:wlc]` Function `wlc [-h|--headers] [--] <command> [args...]` (flags `[wayland.sh:--headers]`, `[wayland.sh:--]`) running a command, printing combined stdout/stderr, and copying output via `wl-copy`.

## Invariants
- `[git.sh:gitignore]` Requires at least one pattern and a valid Git repository (`git rev-parse --show-toplevel`); ensures non-empty `.gitignore` ends with a newline and skips existing whole-line matches (`rg -Fxq`).
- `[git.sh:gacp]` Requires a non-empty `$1` commit message (returns `1` otherwise) and pushes the active branch (`git branch --show-current`) to `origin`.
- `[git.sh:_gwt_entries]` / `[git.sh:gwt]` / `[git.sh:_gwt_complete]` Parses `git worktree list --porcelain` excluding bare and missing directories, requires a Git repository (`git rev-parse --git-common-dir`) except for `-` and `-h`/`--help`, completes first-argument labels only under Bash (`BASH_VERSION`), and treats `fzf` exit code `130` (user cancel) as `0` while returning `1` when no worktree matches.
- `[interactive.sh:bind]` and `[interactive.sh:fastfetch]` Activate only in interactive shells (`[[ $- == *i* ]]`, and `BASH_VERSION` for `bind`).
- `[interactive.sh:nix]` Invokes `_get_nix_gh_token` only if declared as a function (`declare -F`), injects `-L` only on `nix flake check` when neither `--log-format` nor `-L` is present, and preserves pre-existing `$NIX_CONFIG`.
- `[jump.sh:fm]` Changes directory only when the Yazi cwd file holds a non-empty path different from `$PWD`; `[jump.sh:_fuzzy_select_dir]`, `[jump.sh:_fuzzy_select_dir_preview]`, `[jump.sh:_fuzzy_search_dir]`, and `[jump.sh:_jump_to]` require an existing target directory (`[[ -d ... ]]`) and abort early on failed selection or `cd`.
- `[pdf.sh:pdf_dc]` Reads fallback password file only when `$2` is empty and the file exists; returns `1` on empty password or missing regular input file; requires exact interactive `y` before overwriting an existing output file and propagates `qpdf`'s exit code.
- `[quicklinks.sh:quicklinks]` Returns `1` when `$HOME/.quicklinks` is absent and returns `0` without execution when `fzf` selection is empty.
- `[secrets.sh:gh-token]` Requires `sops`, `wl-copy`, and an existing `$secrets_file` (`CONFIG_SECRETS_FILE`, default `$HOME/Config/secrets.yaml`); returns `1` on decryption failure or empty token; copies with `-n --sensitive` and unsets local `token`.
- `[secrets.sh:flarectl]` / `[secrets.sh:hostinger]` Inject decrypted env vars only when `$HOME/Config/secrets.yaml` and `sops` exist, otherwise pass through cleanly; `[secrets.sh:_get_nix_gh_token]` decrypts only when `__NIX_GH_TOKEN` is empty and ignores decryption errors (`|| true`).
- `[todo.sh:_todo_active_tasks]` Filters out completed tasks (`select(.done | not)`) and sorts prioritized tasks before unprioritized ones by `.priority` then `.n`; `[todo.sh:todo]` defaults `next|n` to `1` and completes a task only when an active top task exists; `[todo.sh:_todo_color]` colors `^TODO:` footers and `^x ` completed lines gray without applying further highlight rules.
- `[wayland.sh:wlc]` Requires at least one command argument after optional flags, printing usage to stderr and returning `1` otherwise.

## Side Effects
- `[git.sh:gitignore]` Creates/modifies `$GIT_ROOT/.gitignore` on disk and runs `git`/`rg`; `[git.sh:gacp]` stages all changes (`git add -A`), commits, and pushes to remote `origin`; `[git.sh:gwt]` invokes `git` and `fzf`, changes shell `$PWD` via `cd`, and registers Bash completion (`complete -F _gwt_complete gwt`).
- `[interactive.sh:bind]` Mutates Bash readline keybindings; `[interactive.sh:fastfetch]` runs `fastfetch --logo none` at shell startup; `[interactive.sh:nix]` executes `command nix` with per-invocation `NIX_CONFIG` and may invoke `_get_nix_gh_token` inside a command-substitution subshell (`$(...)`), so `__NIX_GH_TOKEN` is not persisted into the parent shell across `nix` invocations unless pre-populated.
- `[jump.sh:fm]` Creates/removes a temp cwd file via `mktemp`/`rm`, runs `yazi`, and mutates shell `$PWD` via `cd`; `[jump.sh:_jump_to]` changes `$PWD` and optionally runs `eza`; `[jump.sh:_fuzzy_select_dir]` / `[jump.sh:_fuzzy_select_dir_preview]` / `[jump.sh:_fuzzy_search_dir]` spawn `fd`, `fzf`, `eza`, and `rg`; `[jump.sh:edit_dir]` opens `nvim`; `[jump.sh:copy_dir]` writes to Wayland clipboard via `wl-copy`.
- `[pdf.sh:pdf_dc]` Reads password file and stdin confirmation, runs `qpdf --decrypt`, and creates/overwrites `${input_file%.pdf}_decrypted.pdf`.
- `[quicklinks.sh:quicklinks]` May create `$HOME/.quicklinks`, runs `bat` + `fzf`, and executes arbitrary commands in the current shell via `eval`.
- `[secrets.sh:gh-token]` Decrypts via `sops` and writes to Wayland clipboard (`wl-copy -n --sensitive`); `[secrets.sh:flarectl]` / `[secrets.sh:hostinger]` run `sops` and spawn wrapped CLIs with per-command credential env vars; `[secrets.sh:_get_nix_gh_token]` runs `sops -d` and caches plaintext token in global shell variable `__NIX_GH_TOKEN`.
- `[todo.sh:todo]` Invokes `tuxedo`, `jq`, and `awk`; `check-next|do-next|dn` mutates `todo.txt` via `tuxedo "do"`; pass-through `*` executes arbitrary `tuxedo` commands.
- `[wayland.sh:wlc]` Runs arbitrary command `"$@"` with `2>&1`, prints output via `tee`, and copies it to Wayland clipboard via `>(wl-copy)`.

## Verification
- Run: `nix build .#checks.x86_64-linux.shellcheck --no-link`
- Full suite: `nix flake check`
