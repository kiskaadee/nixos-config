# Scripts

## Overview
Repository-level automation scripts for verifying workstation configuration integrity. Currently provides the unified local test and static-analysis runner (`scripts/test`) covering shell scripts, Neovim Lua configuration, Python helpers, and NixOS flake checks.

## Interface
- `[scripts/test:#!/usr/bin/env bash]` Executable Bash verification runner invoked directly with no CLI flags or arguments; anchors execution to the repository root relative to `$0`.
- `[scripts/test:find]` Discovers all regular `*.sh` files outside `./.git/*` and passes them, along with `scripts/test` itself, to `[scripts/test:shellcheck -s bash]`, falling back to `[scripts/test:nix-shell -p shellcheck]` via `--run` when `shellcheck` is not on `PATH`.
- `[scripts/test:luacheck]` Lints `home/config/nvim` with `[scripts/test:--globals vim]`, falling back to `[scripts/test:nix-shell -p luaPackages.luacheck]` via `--run` when `luacheck` is not on `PATH`.
- `[scripts/test:ruff check --no-cache]` Lints Python files across `.`, followed by `[scripts/test:ruff format --check]` and `[scripts/test:pyright]`, falling back to `[scripts/test:nix-shell -p ruff pyright]` via `--run` when either `ruff` or `pyright` is absent from `PATH`.
- `[scripts/test:nix flake check -L]` Evaluates and executes NixOS flake sandbox checks with verbose build logs (`-L`).
- `[scripts/test:set -euo pipefail]` Exits non-zero immediately on the first failed check, unset variable, or pipeline error; exits `0` only when all four stages pass.

## Invariants
- `[scripts/test:set -euo pipefail]` Strict fail-fast execution: any command error (`-e`), unset variable (`-u`), or pipeline failure (`-o pipefail`) aborts the script before subsequent stages run.
- `[scripts/test:cd "$(dirname "$0")/.."]` Assumes the script resides one level below the repository root and always runs checks from that parent directory, where `home/config/nvim` and `flake.nix` live.
- `[scripts/test:shellcheck -s bash]` All regular `*.sh` files outside `./.git/*` and `scripts/test` itself must pass ShellCheck under the `bash` dialect.
- `[scripts/test:--globals vim]` Lua files under `home/config/nvim` must pass `luacheck` with only `vim` declared as an allowed global.
- `[scripts/test:ruff check --no-cache]` Python files across `.` must pass Ruff linting without cache, satisfy `[scripts/test:ruff format --check]` without modifying files, and pass `[scripts/test:pyright]` static type checks.
- `[scripts/test:nix flake check -L]` All Nix flake evaluations and sandbox check derivations must succeed.

## Side Effects
- `[scripts/test:cd "$(dirname "$0")/.."]` Changes the script process's current working directory to the repository root.
- `[scripts/test:echo]` Writes stage banners and progress messages to stdout; invoked linters and `[scripts/test:nix flake check -L]` write diagnostics and build logs to stdout/stderr.
- `[scripts/test:nix-shell -p shellcheck]`, `[scripts/test:nix-shell -p luaPackages.luacheck]`, and `[scripts/test:nix-shell -p ruff pyright]` When tools are absent from `PATH`, invokes `nix-shell` to realize those packages into the Nix store.
- `[scripts/test:nix flake check -L]` Evaluates and builds Nix check derivations into the Nix store and updates Nix evaluation caches (no repository source files are mutated; Ruff runs with `--no-cache` and `--check`).

## Verification
- Run: `nix flake check`
- Local full runner: `./scripts/test`
