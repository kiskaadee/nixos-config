# 🛠️ Developer Environment, Toolchains & Neovim
# Compilers, SDKs, language servers, API testing tools, and modular Neovim configuration.

{
  inputs,
  lib,
  pkgs,
  hostName ? "laptop",
  ...
}:

let
  symposium = pkgs.stdenv.mkDerivation rec {
    pname = "symposium";
    version = "0.7.0";

    src = pkgs.fetchurl {
      url = "https://github.com/symposium-dev/symposium/releases/download/symposium-v${version}/symposium-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-2yXCJEdaP/UiocDodX/bNqrPxyoE9juw4pFkQEoXvmM=";
    };

    sourceRoot = ".";

    installPhase = ''
      install -Dm755 symposium $out/bin/symposium
      install -Dm755 cargo-agents $out/bin/cargo-agents
      install -Dm755 symposium-pm-cargo $out/bin/symposium-pm-cargo
    '';

    meta = with pkgs.lib; {
      description = "Collaborative AI toolset for Rust projects";
      homepage = "https://symposium.dev";
      license = with licenses; [
        mit
        asl20
      ];
      platforms = [ "x86_64-linux" ];
      mainProgram = "symposium";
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
    viAlias = true; # Symlink vi -> nvim
    vimAlias = true; # Symlink vim -> nvim

    # Core Editor Settings (Lua-based)
    initLua = builtins.readFile ./config/nvim/init.lua;

    # Declarative Plugin Management
    plugins = with pkgs.vimPlugins; [
      {
        plugin = catppuccin-nvim;
        type = "lua";
        config = builtins.readFile ./config/nvim/catppuccin.lua;
      }
      (nvim-treesitter.withPlugins (
        p: with p; [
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
        ]
      ))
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
    bubblewrap # Unprivileged sandboxing tool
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

    # Python Toolchain, Linter & Language Server
    (python3.withPackages (ps: [
      ps.pyyaml
      ps.debugpy
    ]))
    uv
    ruff
    pyright

    # Node.js, Web & Formatter Tooling
    nodejs
    prettier
    vite-plus

    # Language Servers, Linters & Diagnostics (Zed, Neovim, General)
    nil
    nixd
    nixfmt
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
    google-cloud-sdk # GCP administration utilities
    flarectl # Cloudflare official CLI client
    hostinger-cli # Hostinger official API CLI
    turso-cli # Turso libSQL management CLI
    postgresql # PostgreSQL client utilities (psql, pg_dump)
    pgcli # Postgres client with auto-completion

    # API Testing & Networking
    httpie # User-friendly HTTP/REST client
    websocat # WebSocket client
    grpcurl # gRPC command-line tool
    bind.dnsutils # DNS lookup tools (dig, nslookup)
    doggo # Modern, human-friendly DNS client with DoH/DoT
    openssh # SSH client tools
    sshfs # FUSE-based SSH filesystem mount
    nmap # Network scanner
    arp-scan # ARP packet scanner

    # File & Archive Utilities
    rclone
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
    rbw # Bitwarden CLI client
    sops # Mozilla SOPS CLI
    age # File encryption tool
  ];

  # Background two-way sync for corazoncp shared Google Drive repository
  systemd.user.services = {
    corazoncp-drive-sync = {
      Unit = {
        Description = "Two-way sync between corazoncp/drive and Google Drive";
        After = [
          "network-online.target"
          "graphical-session.target"
        ];
        Wants = [ "network-online.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.bash}/bin/bash /home/kiskaadee/Projects/active/corazoncp/drive/sync-drive.sh";
        Environment = [
          "PATH=${
            pkgs.lib.makeBinPath [
              pkgs.rclone
              pkgs.git
              pkgs.openssh
              pkgs.libnotify
              pkgs.util-linux
              pkgs.findutils
              pkgs.coreutils
            ]
          }"
        ];
      };
    };
  }
  // lib.optionalAttrs (hostName == "desktop") (
    let
      ddnsMonitorPkg = inputs.ddns-monitor.packages.${pkgs.stdenv.hostPlatform.system}.default;
      cfCredentialsCmd = [
        "${pkgs.sops}/bin/sops"
        "-d"
        "--extract"
        "[\"cloudflare\"][\"api_token\"]"
        "/home/kiskaadee/Config/secrets.yaml"
      ];
      ddnsNotifyUpdate = pkgs.writeShellApplication {
        name = "ddns-monitor-notify-update";
        runtimeInputs = [ pkgs.libnotify ];
        text = ''
          notify-send -u normal -a "ddns-monitor" \
            "WAN IP rotated" \
            "Updated ''${DDNS_SUBSCRIBER_COUNT:-?} DNS record(s) to ''${DDNS_NEW_IP:-unknown}." \
            || true
        '';
      };
      ddnsNotifyFailure = pkgs.writeShellApplication {
        name = "ddns-monitor-notify-failure";
        runtimeInputs = [ pkgs.libnotify ];
        text = ''
          unit="''${1:-ddns-monitor}"
          notify-send -u critical -a "ddns-monitor" \
            "DDNS monitor failed" \
            "''${unit}.service failed. Inspect: journalctl --user -u ''${unit}.service -n 30" \
            || true
        '';
      };
      ddnsMonitorConfig = (pkgs.formats.toml { }).generate "ddns-monitor-config.toml" {
        ip_providers = {
          urls = [
            "https://api.ipify.org"
            "https://ifconfig.me/ip"
            "https://icanhazip.com"
          ];
          timeout_secs = 5;
        };
        on_update_command = [ "${ddnsNotifyUpdate}/bin/ddns-monitor-notify-update" ];
        subscribers =
          map
            (domain: {
              provider = "cloudflare";
              inherit domain;
              zone = "roadtotech.me";
              credentials_command = cfCredentialsCmd;
            })
            [
              "roadtotech.me"
              "mail.roadtotech.me"
              "ssh.roadtotech.me"
            ];
      };
    in
    {
      ddns-monitor = {
        Unit = {
          Description = "DDNS WAN IP monitor and Cloudflare updater";
          OnFailure = [ "ddns-monitor-notify-failure@%N.service" ];
        };
        Service = {
          Type = "oneshot";
          StateDirectory = "ddns-monitor";
          TimeoutStartSec = 60;
          SuccessExitStatus = [ 75 ];
          ExecStart = "${ddnsMonitorPkg}/bin/ddns-monitor --config ${ddnsMonitorConfig}";
        };
      };
      ddns-monitor-check = {
        Unit = {
          Description = "Daily DDNS credential and Cloudflare record dry-run check";
          OnFailure = [ "ddns-monitor-notify-failure@%N.service" ];
        };
        Service = {
          Type = "oneshot";
          StateDirectory = "ddns-monitor";
          TimeoutStartSec = 60;
          SuccessExitStatus = [ 75 ];
          ExecStart = "${ddnsMonitorPkg}/bin/ddns-monitor --check --config ${ddnsMonitorConfig}";
        };
      };
      "ddns-monitor-notify-failure@" = {
        Unit = {
          Description = "Notify desktop on %i failure";
        };
        Service = {
          Type = "oneshot";
          ExecStart = "${ddnsNotifyFailure}/bin/ddns-monitor-notify-failure %i";
        };
      };
    }
  );

  systemd.user.timers = lib.optionalAttrs (hostName == "desktop") {
    corazoncp-drive-sync = {
      Unit = {
        Description = "Poll corazoncp shared Google Drive every 3 minutes";
      };
      Timer = {
        OnBootSec = "2m";
        OnUnitActiveSec = "3m";
        Persistent = true;
      };
      Install = {
        WantedBy = [ "timers.target" ];
      };
    };
    ddns-monitor = {
      Unit = {
        Description = "Run ddns-monitor every 30 minutes";
      };
      Timer = {
        OnBootSec = "2m";
        OnUnitActiveSec = "30m";
        Persistent = true;
      };
      Install = {
        WantedBy = [ "timers.target" ];
      };
    };
    ddns-monitor-check = {
      Unit = {
        Description = "Run ddns-monitor --check daily";
      };
      Timer = {
        OnCalendar = "daily";
        RandomizedDelaySec = "15m";
        Persistent = true;
      };
      Install = {
        WantedBy = [ "timers.target" ];
      };
    };
  };
}
