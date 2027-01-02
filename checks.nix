# Linting, Formatting, Host Contract & CLI Verification Checks
# Executed via `nix flake check` or `nix build .#checks.<system>.<check>`

{
  self,
  pkgs,
  lib,
  nixosConfigurations,
  hmLib,
}:
{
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
      laptopHm = laptopCfg.home-manager.users.kiskaadee;
      desktopHm = desktopCfg.home-manager.users.kiskaadee;
      hasManagedSshTarget =
        hmCfg:
        lib.any (f: f.enable && (f.target == ".ssh/config" || f.target == ".ssh")) (
          lib.attrValues hmCfg.home.file
        );
      # Why: in an acyclic DAG, a causal path linkGeneration ->* installSshConfig
      # exists iff adding the reverse edge produces a cycle; index comparison alone
      # can pass on incidental topoSort tie-breaking.
      installSshRunsAfterLinkGen =
        hmCfg:
        let
          dag = hmCfg.home.activation;
          sorted = hmLib.hm.dag.topoSort dag;
          reversed = hmLib.hm.dag.topoSort (
            dag
            // {
              linkGeneration = dag.linkGeneration // {
                after = (dag.linkGeneration.after or [ ]) ++ [ "installSshConfig" ];
              };
            }
          );
        in
        (sorted ? result) && (dag ? linkGeneration) && (dag ? installSshConfig) && !(reversed ? result);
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
    # Why: ~/.ssh/config must be materialized via home.activation after
    # linkGeneration so OpenSSH in user-namespace sandboxes doesn't reject
    # unmapped /nix/store ownership.
    assert lib.assertMsg (
      !(hasManagedSshTarget laptopHm)
    ) "laptop must not manage .ssh or .ssh/config as a Home Manager symlink";
    assert lib.assertMsg (
      !(hasManagedSshTarget desktopHm)
    ) "desktop must not manage .ssh or .ssh/config as a Home Manager symlink";
    assert lib.assertMsg (
      laptopHm.home.activation ? installSshConfig
    ) "laptop must define home.activation.installSshConfig";
    assert lib.assertMsg (
      desktopHm.home.activation ? installSshConfig
    ) "desktop must define home.activation.installSshConfig";
    assert lib.assertMsg (installSshRunsAfterLinkGen laptopHm)
      "laptop installSshConfig must run after linkGeneration in an acyclic DAG";
    assert lib.assertMsg (installSshRunsAfterLinkGen desktopHm)
      "desktop installSshConfig must run after linkGeneration in an acyclic DAG";
    pkgs.runCommand "check-host-contracts"
      {
        LAPTOP_SSH_ACTIVATION = pkgs.writeText "laptop-install-ssh-config.sh" laptopHm.home.activation.installSshConfig.data;
        DESKTOP_SSH_ACTIVATION = pkgs.writeText "desktop-install-ssh-config.sh" desktopHm.home.activation.installSshConfig.data;
      }
      ''
        bash ${./scripts/checks/host-contracts.sh}
        touch $out
      '';

  # Tmux configuration syntax, binding & SSH-guarded clipboard check
  tmux-conf =
    pkgs.runCommand "check-tmux-conf"
      {
        nativeBuildInputs = [ pkgs.tmux ];
        TMUX_CONF = "${self}/home/config/tmux.conf";
      }
      ''
        bash ${./scripts/checks/tmux-conf.sh}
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
    pkgs.runCommand "check-cli-help"
      {
        CLI_BIN = cliBin;
      }
      ''
        bash ${./scripts/checks/cli-help.sh} ${lib.escapeShellArgs cliNames}
        touch $out
      '';
}
