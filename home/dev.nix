# 🛠️ Developer Environment, Toolchains & Neovim
# Compilers, SDKs, language servers, API testing tools, and modular Neovim configuration.

{ inputs, pkgs, ... }:

let
  symposium = pkgs.stdenv.mkDerivation rec {
    pname = "symposium";
    version = "0.5.1";

    src = pkgs.fetchurl {
      url = "https://github.com/symposium-dev/symposium/releases/download/symposium-v${version}/cargo-agents-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-/YhTLS/Rmp4tx6xhL/awYDAiebH9+4dssfL0lRmtzHk=";
    };

    sourceRoot = ".";

    installPhase = ''
      install -Dm755 cargo-agents $out/bin/cargo-agents
      ln -s $out/bin/cargo-agents $out/bin/symposium
    '';

    meta = with pkgs.lib; {
      description = "Collaborative AI toolset for Rust projects (cargo-agents)";
      homepage = "https://symposium.dev";
      license = with licenses; [ mit asl20 ];
      platforms = [ "x86_64-linux" ];
      mainProgram = "cargo-agents";
    };
  };

  hostinger-cli = pkgs.stdenv.mkDerivation rec {
    pname = "hostinger-cli";
    version = "4.1.4";

    src = pkgs.fetchurl {
      url = "https://github.com/hostinger/api-cli/releases/download/v${version}/hostinger-${version}-linux-amd64.tar.gz";
      hash = "sha256-DGliGk9wuSnf2HbCkQDcEbSv1TWmV9W4Jw7LWqCcj4E=";
    };

    sourceRoot = ".";

    installPhase = ''
      install -Dm755 hostinger $out/bin/hostinger
      install -Dm644 completions/hostinger.bash $out/share/bash-completion/completions/hostinger
    '';

    meta = with pkgs.lib; {
      description = "Official Hostinger API Command Line Interface";
      homepage = "https://github.com/hostinger/api-cli";
      license = licenses.mit;
      platforms = [ "x86_64-linux" ];
      mainProgram = "hostinger";
    };
  };

  gitea-cli = pkgs.stdenv.mkDerivation rec {
    pname = "gitea-cli";
    version = "1.0.0";

    src = pkgs.fetchurl {
      url = "https://gitea.com/gitea/cli/releases/download/v${version}/gitea-cli-${version}-linux-amd64";
      hash = "sha256-f/q+QV0F380YtJfVe0nIJHZLq5vvCUrPiQyWRZNsM8E=";
    };

    dontUnpack = true;

    nativeBuildInputs = [ pkgs.installShellFiles ];

    installPhase = ''
      install -Dm755 $src $out/bin/gt

      # Generate and install shell completions
      installShellCompletion --cmd gt \
        --bash <($out/bin/gt completion bash) \
        --fish <($out/bin/gt completion fish) \
        --zsh <($out/bin/gt completion zsh)
    '';

    meta = with pkgs.lib; {
      description = "Official command-line tool for Gitea (successor to tea)";
      homepage = "https://gitea.com/gitea/cli";
      license = licenses.mit;
      platforms = [ "x86_64-linux" ];
      mainProgram = "gt";
    };
  };

  vite-plus = pkgs.stdenv.mkDerivation rec {
    pname = "vite-plus";
    version = "1.9.0";

    src = pkgs.fetchurl {
      url = "https://registry.npmjs.org/@voidzero-dev/vite-plus-cli-linux-x64-gnu/-/vite-plus-cli-linux-x64-gnu-${version}.tgz";
      hash = "sha256-rvTJ8q/z9FrSFfcoYCiGfz2XH5lGJjSuMhvo0oTt7gk=";
    };

    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];

    installPhase = ''
      install -Dm755 vp $out/bin/vp
    '';

    meta = with pkgs.lib; {
      description = "The Unified Toolchain for the Web (vp CLI)";
      homepage = "https://viteplus.dev/guide";
      license = licenses.mit;
      platforms = [ "x86_64-linux" ];
      mainProgram = "vp";
    };
  };

  # Expose codelldb adapter binary from the vscode-lldb extension
  codelldb = pkgs.runCommand "codelldb" { } ''
    mkdir -p $out/bin
    ln -s ${pkgs.vscode-extensions.vadimcn.vscode-lldb}/share/vscode/extensions/vadimcn.vscode-lldb/adapter/codelldb $out/bin/codelldb
  '';
in
{
  # Neovim CLI & IDE Editor Configuration
  programs.neovim = {
    enable = true;
    defaultEditor = true; # Make neovim the default $EDITOR
    viAlias = true;       # Symlink vi -> nvim
    vimAlias = true;      # Symlink vim -> nvim

    # Core Editor Settings (Lua-based)
    initLua = builtins.readFile ./config/nvim/init.lua;

    # Declarative Plugin Management
    plugins = with pkgs.vimPlugins; [
      {
        plugin = catppuccin-nvim;
        type = "lua";
        config = builtins.readFile ./config/nvim/catppuccin.lua;
      }
      (nvim-treesitter.withPlugins (p: with p; [
        python
        rust
        nix
        lua
        java
        javascript
        typescript
        markdown
        kdl
        toml
        bash
      ]))
      # Optional future upgrade: `rustaceanvim` auto-launches `cargo test`/runnables
      # under `codelldb`, adds macro expansion, and replaces `rust_analyzer` in `lsp.lua` if adopted.
      {
        plugin = nvim-lspconfig;
        type = "lua";
      }
      {
        plugin = fzf-lua;
      }
      {
        plugin = crates-nvim;
      }
      {
        plugin = nvim-dap;
      }
      {
        plugin = nvim-dap-ui;
      }
    ];
  };

  # Declarative configuration files for Neovim (lsp.lua & dap.lua loaded dynamically via init.lua)
  home.file.".config/nvim/lsp.lua".source = ./config/nvim/lsp.lua;
  home.file.".config/nvim/dap.lua".source = ./config/nvim/dap.lua;

  # Developer packages & Toolchains
  home.packages = with pkgs; [
    # AI Assistant Companion & Agent Orchestration
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli
    herdr
    codex
    opencode
    bubblewrap       # Unprivileged sandboxing tool
    pi-coding-agent
    symposium

    # Rust Toolchain & Language Server
    cargo
    rustc
    rustfmt
    clippy
    rust-analyzer
    codelldb
    gcc

    # Python Package Runner & Toolchain (LSPs/linters managed per-project)
    (python3.withPackages (ps: [
      ps.pyyaml
      ps.debugpy
    ]))
    uv

    # Node.js, Web & Formatter Tooling
    nodejs
    prettier
    vite-plus

    # Language Servers, Linters & Diagnostics (Zed, Neovim, General)
    nil
    nixd
    jdt-language-server
    typescript-language-server
    lua-language-server
    luaPackages.luacheck
    taplo
    marksman
    shellcheck
    vscode-langservers-extracted
    lemminx

    # Cloud CLI, Git Forge & Database Management
    gitea-cli        # Gitea official CLI client (gt, successor to tea)
    google-cloud-sdk # GCP administration utilities
    flarectl         # Cloudflare official CLI client
    hostinger-cli    # Hostinger official API CLI
    turso-cli        # Turso libSQL management CLI
    postgresql       # PostgreSQL client utilities (psql, pg_dump)
    pgcli            # Postgres client with auto-completion

    # API Testing & Networking
    httpie           # User-friendly HTTP/REST client
    bruno            # Fast, git-friendly GUI API client
    websocat         # WebSocket client
    grpcurl          # gRPC command-line tool
    bind.dnsutils    # DNS lookup tools (dig, nslookup)
    doggo            # Modern, human-friendly DNS client with DoH/DoT
    openssh          # SSH client tools
    sshfs            # FUSE-based SSH filesystem mount
    nmap             # Network scanner
    arp-scan         # ARP packet scanner

    # File & Archive Utilities
    wget
    zip
    unzip
    unrar
    rsync
    aria2

    # CLI Productivity & Text Processing
    ripgrep
    fd
    glow
    jq
    tree
    sqlite
    bc
    qpdf
    poppler-utils
    pandoc
    tty-clock
    curl
    parallel
    tuxedo

    # Secrets Management
    rbw              # Bitwarden CLI client
    sops             # Mozilla SOPS CLI
    age              # File encryption tool
  ];

  # Background two-way sync for corazoncp shared Google Drive repository
  systemd.user.services.corazoncp-drive-sync = {
    Unit = {
      Description = "Two-way sync between corazoncp/drive and Google Drive";
      After = [ "network-online.target" "graphical-session.target" ];
      Wants = [ "network-online.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.bash}/bin/bash /home/kiskaadee/Projects/active/corazoncp/drive/sync-drive.sh";
      Environment = [
        "PATH=${pkgs.lib.makeBinPath [ pkgs.rclone pkgs.git pkgs.openssh pkgs.libnotify pkgs.util-linux pkgs.findutils pkgs.coreutils ]}"
      ];
    };
  };

  systemd.user.timers.corazoncp-drive-sync = {
    Unit = {
      Description = "Poll corazoncp shared Google Drive every 15 minutes";
    };
    Timer = {
      OnBootSec = "2m";
      OnUnitActiveSec = "15m";
      Persistent = true;
    };
    Install = {
      WantedBy = [ "timers.target" ];
    };
  };
}
