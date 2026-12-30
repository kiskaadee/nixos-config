{
  description = "Kiskaadee's Declarative NixOS Workstation Configurations (laptop & desktop)";

  # --- External Repositories & Flake Inputs ---
  inputs = {
    # NixOS Unstable channel - official project-hosted zstd tarball
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

    # Home Manager - manages user-space configurations, dotfiles, and shell environments
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankMaterialShell (DMS) - core custom desktop shell environment and panel
    dms = {
      url = "github:AvengeMedia/DankMaterialShell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # dgop - companion system monitoring / daemon utility for DankMaterialShell
    dgop = {
      url = "github:AvengeMedia/dgop";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # dank-greeter - greetd login screen with Dank Material aesthetic
    dank-greeter = {
      url = "github:AvengeMedia/dank-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankCalendar - calendar daemon and UI for DMS
    dankcalendar = {
      url = "github:AvengeMedia/dankcalendar";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankSearch - fast indexed filesystem search for DMS
    danksearch = {
      url = "github:AvengeMedia/danksearch";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Antigravity Suite (CLI, Desktop GUI, IDE) - community flake providing automated updates
    antigravity = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # new-repo - Automated repository provisioning CLI across Gitea and GitHub
    new-repo = {
      url = "github:kiskaadee/new-repo";
      flake = false;
    };

    # ddns-monitor - Automated WAN IP monitor and Cloudflare DNS updater (desktop only)
    ddns-monitor = {
      url = "github:kiskaadee/ddns-monitor";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # --- System Outputs ---
  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      dms,
      dgop,
      dank-greeter,
      dankcalendar,
      danksearch,
      antigravity,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = nixpkgs.lib;

      mkWorkstation =
        { hostName, systemModule }:
        lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            systemModule
            inputs.dank-greeter.nixosModules.default
            inputs.dankcalendar.nixosModules.default

            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              # ~/.ssh/config is kept as a user-owned regular file (see the
              # de-symlink workaround), so HM hits an occupied .backup path.
              home-manager.overwriteBackup = true;
              home-manager.extraSpecialArgs = { inherit inputs hostName; };
              home-manager.users.kiskaadee = {
                imports = [
                  ./home
                  inputs.danksearch.homeModules.default
                ];
              };
            }
          ];
        };

      nixosConfigurations = {
        # 💻 LAPTOP HOST (Mobile Workstation)
        laptop = mkWorkstation {
          hostName = "laptop";
          systemModule = ./system/hosts/laptop;
        };

        # 🖥️ DESKTOP HOST (Main Workstation — AMD Radeon 780M + LVM)
        desktop = mkWorkstation {
          hostName = "desktop";
          systemModule = ./system/hosts/desktop;
        };
      };
    in
    {
      # --- Linting, Formatting & Static Analysis Checks ---
      # Executed via `nix flake check` or `nix build .#checks.<system>.<check>`
      checks.${system} = {
        # Nix formatting check via nixfmt (excluding generated hardware scans)
        nixfmt =
          pkgs.runCommand "check-nixfmt"
            {
              nativeBuildInputs = [ pkgs.nixfmt ];
            }
            ''
              echo "❄️ [Nixfmt] Checking Nix formatting..."
              find ${self} -type f -name "*.nix" ! -name "hardware-configuration.nix" -exec nixfmt --check {} +
              echo "✅ [Nixfmt] All Nix files properly formatted!"
              touch $out
            '';

        # Shell script linting via ShellCheck
        shellcheck =
          pkgs.runCommand "check-shellcheck"
            {
              nativeBuildInputs = [ pkgs.shellcheck ];
            }
            ''
              echo "🐚 [ShellCheck] Checking shell scripts..."
              find ${self} -type f -name "*.sh" -exec shellcheck -s bash {} +
              shellcheck -s bash ${self}/scripts/test
              shellcheck -s bash ${self}/.githooks/pre-commit
              echo "✅ [ShellCheck] All shell scripts passed!"
              touch $out
            '';

        # Lua linting via luacheck
        luacheck =
          pkgs.runCommand "check-luacheck"
            {
              nativeBuildInputs = [ pkgs.luaPackages.luacheck ];
            }
            ''
              echo "🌙 [Lua] Checking Neovim Lua configuration..."
              luacheck ${self}/home/config/nvim --globals vim
              echo "✅ [Lua] All Lua files passed!"
              touch $out
            '';

        # Python linting via ruff
        ruff-lint =
          pkgs.runCommand "check-ruff-lint"
            {
              nativeBuildInputs = [ pkgs.ruff ];
            }
            ''
              echo "🐍 [Ruff] Running Python linter (ruff check)..."
              ruff check --no-cache ${self}
              echo "✅ [Ruff] All Python files passed linting!"
              touch $out
            '';

        # Python formatting check via ruff
        ruff-format =
          pkgs.runCommand "check-ruff-format"
            {
              nativeBuildInputs = [ pkgs.ruff ];
            }
            ''
              echo "🎨 [Ruff] Checking Python formatting (ruff format)..."
              ruff format --check ${self}
              echo "✅ [Ruff] All Python files properly formatted!"
              touch $out
            '';

        # Python static type analysis via pyright
        pyright =
          pkgs.runCommand "check-pyright"
            {
              nativeBuildInputs = [ pkgs.pyright ];
            }
            ''
              echo "🔬 [Pyright] Running Python type analysis..."
              pyright ${self}
              echo "✅ [Pyright] All Python type checks passed!"
              touch $out
            '';

        # Host specialization & SSH scoping contract verification
        host-contracts =
          let
            laptopCfg = nixosConfigurations.laptop.config;
            desktopCfg = nixosConfigurations.desktop.config;
            laptopSshFile =
              pkgs.writeText "laptop-ssh-config"
                laptopCfg.home-manager.users.kiskaadee.home.file.".ssh/config".text;
            desktopSshFile =
              pkgs.writeText "desktop-ssh-config"
                desktopCfg.home-manager.users.kiskaadee.home.file.".ssh/config".text;
          in
          assert lib.assertMsg (
            laptopCfg.networking.hostName == "laptop"
          ) "laptop hostName must equal 'laptop'";
          assert lib.assertMsg (
            desktopCfg.networking.hostName == "desktop"
          ) "desktop hostName must equal 'desktop'";
          assert lib.assertMsg desktopCfg.hardware.graphics.enable
            "desktop hardware.graphics.enable must be true";
          assert lib.assertMsg desktopCfg.hardware.graphics.enable32Bit
            "desktop hardware.graphics.enable32Bit must be true";
          assert lib.assertMsg (
            desktopCfg.fileSystems."/".device == "/dev/mapper/nixos_vg-root"
          ) "desktop root filesystem must use /dev/mapper/nixos_vg-root";
          assert lib.assertMsg (
            !(laptopCfg.home-manager.users.kiskaadee.systemd.user.timers ? corazoncp-drive-sync)
          ) "corazoncp-drive-sync timer must not be defined on laptop";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.timers ? corazoncp-drive-sync
          ) "corazoncp-drive-sync timer must be defined on desktop";
          assert lib.assertMsg (
            laptopCfg.users.users.kiskaadee.linger != true
          ) "kiskaadee linger must not be enabled on laptop";
          assert lib.assertMsg (
            desktopCfg.users.users.kiskaadee.linger == true
          ) "kiskaadee linger must be true on desktop";
          assert lib.assertMsg (
            !(laptopCfg.home-manager.users.kiskaadee.systemd.user.services ? ddns-monitor)
          ) "ddns-monitor service must not be defined on laptop";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.services ? ddns-monitor
          ) "ddns-monitor service must be defined on desktop";
          assert lib.assertMsg (
            !(laptopCfg.home-manager.users.kiskaadee.systemd.user.timers ? ddns-monitor)
          ) "ddns-monitor timer must not be defined on laptop";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.timers ? ddns-monitor
          ) "ddns-monitor timer must be defined on desktop";
          assert lib.assertMsg (
            !(laptopCfg.home-manager.users.kiskaadee.systemd.user.services ? ddns-monitor-check)
          ) "ddns-monitor-check service must not be defined on laptop";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.services ? ddns-monitor-check
          ) "ddns-monitor-check service must be defined on desktop";
          assert lib.assertMsg (
            !(laptopCfg.home-manager.users.kiskaadee.systemd.user.timers ? ddns-monitor-check)
          ) "ddns-monitor-check timer must not be defined on laptop";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.timers ? ddns-monitor-check
          ) "ddns-monitor-check timer must be defined on desktop";
          assert lib.assertMsg (
            !(laptopCfg.home-manager.users.kiskaadee.systemd.user.services ? "ddns-monitor-notify-failure@")
          ) "ddns-monitor-notify-failure@ service must not be defined on laptop";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.services ? "ddns-monitor-notify-failure@"
          ) "ddns-monitor-notify-failure@ service must be defined on desktop";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.services.ddns-monitor.Unit.OnFailure == [
              "ddns-monitor-notify-failure@%N.service"
            ]
          ) "ddns-monitor service must trigger ddns-monitor-notify-failure@%N.service OnFailure";
          assert lib.assertMsg (
            desktopCfg.home-manager.users.kiskaadee.systemd.user.services.ddns-monitor-check.Unit.OnFailure == [
              "ddns-monitor-notify-failure@%N.service"
            ]
          ) "ddns-monitor-check service must trigger ddns-monitor-notify-failure@%N.service OnFailure";
          pkgs.runCommand "check-host-contracts" { } ''
            echo "🖥️ [Host Contracts] Verifying laptop vs desktop SSH scoping..."
            for h in "Host server-remote"; do
              grep -Fq "$h" ${laptopSshFile}
              if grep -Fq "$h" ${desktopSshFile}; then
                echo "ERROR: '$h' leaked into desktop .ssh/config" >&2
                exit 1
              fi
            done
            for h in "Host laptop" "Host desktop" "Host webos-tv" "Host phone" "Host tablet" "Host *"; do
              grep -Fq "$h" ${laptopSshFile}
              grep -Fq "$h" ${desktopSshFile}
            done
            echo "✅ [Host Contracts] All host-specialization contracts passed!"
            touch $out
          '';

        # Tmux configuration syntax, binding & SSH-guarded clipboard check
        tmux-conf =
          pkgs.runCommand "check-tmux-conf"
            {
              nativeBuildInputs = [ pkgs.tmux ];
            }
            ''
              echo "🪟 [Tmux] Checking home/config/tmux.conf..."
              sock="$TMPDIR/tmux-check.sock"
              cleanup() { tmux -S "$sock" kill-server 2>/dev/null || true; }
              trap cleanup EXIT
              tmux -S "$sock" -f /dev/null new-session -d -s check
              tmux -S "$sock" source-file ${self}/home/config/tmux.conf
              root_keys=$(tmux -S "$sock" list-keys -T root)
              for k in "M-Left" "M-Down" "M-Up" "M-Right" "M-S-Left" "M-S-Right"; do
                grep -Fq "$k" <<< "$root_keys"
              done
              tmux -S "$sock" list-keys -T copy-mode-vi | grep -Eq 'copy-mode-vi +y +send-keys -X copy-pipe-and-cancel$'
              [ "$(tmux -S "$sock" show-options -sv set-clipboard)" = "on" ]
              env_vars=$(tmux -S "$sock" show-options -gv update-environment)
              for v in WAYLAND_DISPLAY XDG_RUNTIME_DIR NIRI_SOCKET; do
                grep -Fxq "$v" <<< "$env_vars"
              done
              copy_cmd=$(tmux -S "$sock" show-options -sv copy-command)
              sh -n -c "$copy_cmd"
              mkdir -p "$TMPDIR/bin"
              printf '#!/bin/sh\ncat > "%s/clip"\n' "$TMPDIR" > "$TMPDIR/bin/wl-copy"
              chmod +x "$TMPDIR/bin/wl-copy"
              env -u SSH_CONNECTION PATH="$TMPDIR/bin:$PATH" WAYLAND_DISPLAY="wayland-1" sh -c "$copy_cmd" <<< "local-clip"
              [ "$(cat "$TMPDIR/clip")" = "local-clip" ]
              rm -f "$TMPDIR/clip"
              PATH="$TMPDIR/bin:$PATH" WAYLAND_DISPLAY="wayland-1" SSH_CONNECTION="1.2.3.4 1234 5.6.7.8 22" sh -c "$copy_cmd" <<< "ssh-clip"
              [ ! -e "$TMPDIR/clip" ]
              env -u WAYLAND_DISPLAY -u SSH_CONNECTION PATH="$TMPDIR/bin:$PATH" sh -c "$copy_cmd" <<< "headless-clip"
              [ ! -e "$TMPDIR/clip" ]
              echo "✅ [Tmux] tmux.conf parsed and passed binding & clipboard guard checks!"
              touch $out
            '';

        # Niri KDL configuration validation
        niri-kdl =
          pkgs.runCommand "check-niri-kdl"
            {
              nativeBuildInputs = [ pkgs.niri ];
            }
            ''
              echo "📐 [Niri] Validating home/config/niri/config.kdl..."
              HOME="$TMPDIR" XDG_RUNTIME_DIR="$TMPDIR" niri validate -c ${self}/home/config/niri/config.kdl
              echo "✅ [Niri] KDL configuration is valid!"
              touch $out
            '';

        # Custom CLI --help contract verification (exit 0, real command name, no /nix/store/ leaks)
        cli-help =
          let
            cliNames = [
              "bundle-project"
              "cf-ddns"
              "gh-check-token"
              "paperctl"
              "record"
              "tmux-sessionizer"
              "transcribe"
            ];
            hmPkgs = nixosConfigurations.laptop.config.home-manager.users.kiskaadee.home.packages;
            cliPackages = builtins.filter (p: builtins.elem (p.name or "") cliNames) hmPkgs;
            cliBin = pkgs.symlinkJoin {
              name = "cli-help-bin";
              paths = cliPackages;
            };
          in
          assert lib.assertMsg (builtins.length cliPackages == builtins.length cliNames)
            "cli-help: expected all ${toString (builtins.length cliNames)} custom CLI packages in laptop home.packages";
          pkgs.runCommand "check-cli-help" { } ''
            echo "📖 [CLI Help] Verifying -h / --help contracts for custom wrappers..."
            for cmd in ${lib.concatStringsSep " " cliNames}; do
              bin="${cliBin}/bin/$cmd"
              [ -x "$bin" ] || { echo "Missing executable: $bin" >&2; exit 1; }
              for flag in -h --help; do
                help_out=$(HOME="$TMPDIR" XDG_CACHE_HOME="$TMPDIR/cache" XDG_VIDEOS_DIR="$TMPDIR/videos" "$bin" "$flag")
                if ! grep -iFq "usage: $cmd" <<< "$help_out"; then
                  echo "ERROR: '$cmd $flag' missing 'Usage: $cmd' in stdout" >&2
                  printf '%s\n' "$help_out" >&2
                  exit 1
                fi
                if grep -Fq "/nix/store/" <<< "$help_out"; then
                  echo "ERROR: '$cmd $flag' leaked /nix/store/ path in stdout" >&2
                  printf '%s\n' "$help_out" >&2
                  exit 1
                fi
              done
            done
            for sub in scan print status; do
              for flag in -h --help; do
                help_out=$(HOME="$TMPDIR" XDG_CACHE_HOME="$TMPDIR/cache" "${cliBin}/bin/paperctl" "$sub" "$flag")
                if ! grep -Fq "Usage: paperctl $sub" <<< "$help_out"; then
                  echo "ERROR: 'paperctl $sub $flag' missing 'Usage: paperctl $sub' in stdout" >&2
                  printf '%s\n' "$help_out" >&2
                  exit 1
                fi
                if grep -Fq "/nix/store/" <<< "$help_out"; then
                  echo "ERROR: 'paperctl $sub $flag' leaked /nix/store/ path in stdout" >&2
                  printf '%s\n' "$help_out" >&2
                  exit 1
                fi
              done
            done
            echo "✅ [CLI Help] All custom CLI wrappers passed -h / --help checks!"
            touch $out
          '';
      };

      # Official Nix formatter (`nix fmt`), excluding generated hardware scans
      formatter.${system} = pkgs.nixfmt-tree.override {
        settings.formatter.nixfmt.excludes = [ "system/hosts/*/hardware-configuration.nix" ];
      };

      # Declarative dev shell for editing the configuration repository
      devShells.${system} = {
        default = pkgs.mkShell {
          packages = with pkgs; [
            nixfmt
            shellcheck
            luaPackages.luacheck
            ruff
            pyright
          ];
        };
      };

      inherit nixosConfigurations;
    };
}
