# 🐚 User Shell, Terminal Multiplexing & Git Environment
# Bash aliases, modular shell scripts, Git, Delta, Gh, Direnv, SSH client, Tmux, Starship, and Fastfetch.

{
  config,
  inputs,
  lib,
  pkgs,
  hostName ? "laptop",
  ...
}:

let
  # Hermetic packaging for project-driven persistent terminal workspaces
  tmuxSessionizer = pkgs.writeShellApplication {
    name = "tmux-sessionizer";
    runtimeInputs = with pkgs; [
      bash
      coreutils
      gnused
      gawk
      gnugrep
      fd
      fzf
      tmux
    ];
    text = builtins.readFile ./scripts/tmux-sessionizer.sh;
  };

  # Declarative provisioning CLI packaged hermetically from remote flake input
  newRepo =
    pkgs.runCommand "new-repo"
      {
        nativeBuildInputs = [ pkgs.python3 ];
      }
      ''
        mkdir -p $out/bin
        cp ${inputs.new-repo}/new_repo.py $out/bin/new-repo
        chmod +x $out/bin/new-repo
        patchShebangs $out/bin/new-repo
      '';

  # Hermetic packaging for local audio transcription via whisper-cpp
  transcribeCli = pkgs.writeShellApplication {
    name = "transcribe";
    runtimeInputs = with pkgs; [
      bash
      coreutils
      gnused
      gnugrep
      ffmpeg-headless
      whisper-cpp
      wl-clipboard
      curl
    ];
    text = builtins.readFile ./scripts/transcribe.sh;
  };

  # Quick manual/automation DDNS updater for Cloudflare homelab domain
  cfDdns = pkgs.writeShellApplication {
    name = "cf-ddns";
    runtimeInputs = with pkgs; [
      bash
      coreutils
      curl
      jq
      sops
      flarectl
      bind.dnsutils
    ];
    text = builtins.readFile ./scripts/cf-ddns.sh;
  };

  # Hermetic GitHub token status, scope & expiration checker (with SOPS dot-key support)
  ghCheckToken = pkgs.writeShellApplication {
    name = "gh-check-token";
    runtimeInputs = with pkgs; [
      bash
      coreutils
      curl
      gnugrep
      jq
      sops
    ];
    text = builtins.readFile ./scripts/gh-check-token.sh;
  };

  # Unified Epson scanner (SANE) & printer (CUPS) CLI wrapper
  paperctlCli = pkgs.writeShellApplication {
    name = "paperctl";
    runtimeInputs = with pkgs; [
      bash
      coreutils
      gnugrep
      gnused
      sane-backends
      cups
      img2pdf
    ];
    text = builtins.readFile ./scripts/paperctl.sh;
  };

  # Hermetic atomic installer for ~/.ssh/config (user-owned 0600 regular file)
  installSshConfig = pkgs.writeShellApplication {
    name = "install-ssh-config";
    runtimeInputs = [ pkgs.coreutils ];
    text = builtins.readFile ./activation/install-ssh-config.sh;
  };
in
{
  home.packages = [
    tmuxSessionizer
    newRepo
    transcribeCli
    cfDdns
    ghCheckToken
    paperctlCli
    inputs.dgop.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  programs = {
    # 🌟 Git Version Control Configuration
    git = {
      enable = true;
      settings = {
        user = {
          name = "kiskaadee";
          email = "fcortesbio@gmail.com";
        };
        alias = {
          st = "status";
          co = "checkout";
          br = "branch";

          # Undo/Modify
          unstage = "reset HEAD --";
          amend = "commit --amend --no-edit";
          undo = "reset --soft HEAD~1";

          # Workflow
          sync = "!git fetch -p && git pull";
          main = "checkout main";
          last = "log -1 HEAD";

          # Extra aliases from legacy git-ready
          dc = "!f() { git diff \"$@\" | wl-copy; }; f";
          acp = "!f() { git add -A && git commit -m \"$2\" && git push origin \"$1\"; }; f";
          nuke = "!f() { git reset --hard origin/$(git rev-parse --abbrev-ref HEAD) && git clean -fd; }; f";
          lg = "log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(bold yellow)%d%C(reset)' --all";
          standup = "!git log --since='24 hours ago' --oneline --author=\"$(git config user.email)\"";
          gsp = "!git stash && git pull";
          gfo = "fetch origin";
          gcredential = "config credential.helper store";
        };
        core.editor = "nvim";
        init.defaultBranch = "main";
        merge.conflictstyle = "zdiff3";
        pull.rebase = true;
      };
    };

    # Syntax-highlighting pager for git
    delta = {
      enable = true;
      enableGitIntegration = true;
      options = {
        navigate = true;
        side-by-side = true;
        line-numbers = true;
        hyperlinks = true;
      };
    };

    # ⚡ Direnv - Automatic environment loading for Nix dev shells
    direnv = {
      enable = true;
      enableBashIntegration = true;
      nix-direnv.enable = true;
    };

    # GitHub CLI
    gh = {
      enable = true;
      settings = {
        git_protocol = "ssh";
        editor = "nvim";
        prompt = "enabled";

        aliases = {
          co = "pr checkout";
          pv = "pr review";
          vw = "repo view --web";
        };
      };
    };

    # 🔑 SSH Client Configuration
    ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings = {
        "*" = {
          ServerAliveInterval = 15;
          ServerAliveCountMax = 3;
        };
        laptop = {
          HostName = "192.168.1.32";
          User = "kiskaadee";
          Port = 22;
        };
        desktop = {
          HostName = "192.168.1.36";
          User = "kiskaadee";
          Port = 22;
        };
        "webos-tv" = {
          HostName = "192.168.1.11";
          User = "prisoner";
          Port = 9922;
          IdentityFile = "~/.ssh/webos_rsa";
          HostKeyAlgorithms = "+ssh-rsa";
          PubkeyAcceptedAlgorithms = "+ssh-rsa";
        };
        phone = {
          HostName = "192.168.1.46";
          User = "u0_a56";
          Port = 8022;
          IdentityFile = "~/.ssh/id_ed25519";
          IdentitiesOnly = true;
        };
        tablet = {
          HostName = "192.168.1.5";
          User = "u0_a259";
          Port = 8022;
          IdentityFile = "~/.ssh/id_ed25519";
          IdentitiesOnly = true;
        };
      }
      // lib.optionalAttrs (hostName == "laptop") {
        server-remote = {
          HostName = "ssh.roadtotech.me";
          Port = 2222;
        };
      };
    };

    # 🗺️ Navigation & Directory Listing
    zoxide = {
      enable = true;
      enableBashIntegration = true;
      options = [
        "--cmd cd"
      ];
    };

    fzf = {
      enable = true;
      enableBashIntegration = true;
    };

    eza = {
      enable = true;
      enableBashIntegration = true;
      extraOptions = [
        "--group-directories-first"
        "--header"
        "--icons"
      ];
    };

    tealdeer = {
      enable = true;
      settings.updates.auto_update = true;
    };

    # Catppuccin syntax-highlighted cat replacement
    bat = {
      enable = true;
    };

    # 🖥️ Terminal Multiplexer (Tmux)
    tmux = {
      enable = true;
      extraConfig = builtins.readFile ./config/tmux.conf;
    };

    # 🚀 Cross-Shell Prompt (Starship)
    starship = {
      enable = true;
      enableBashIntegration = true;
      settings = builtins.fromTOML (builtins.readFile ./config/starship.toml);
    };

    # 📊 System Information Dashboard (Fastfetch)
    fastfetch.enable = true;

    # 🐚 Bash Shell Configuration
    bash = {
      enable = true;
      enableCompletion = true;

      shellAliases = {
        zed = "zeditor";
        reload = "exec $SHELL";
        ts = "tmux-sessionizer";
        check = "~/Config/scripts/test";
        nfc = "nix flake check -L";
        ff = "fastfetch --logo none";
        p3 = "python3";
        scan = "paperctl scan";

        # System Navigation
        ".." = "cd ..";
        "..." = "cd ../..";
        "...." = "cd ../../..";
        "....." = "cd ../../../..";

        # System Administration
        nix-switch = "sudo nixos-rebuild switch --flake ~/Config#$(hostname)";
        sys = "dgop";
        wifi = "nmtui";

        # Audio Control
        vol1 = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.2";
        vol2 = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.4";
        vol3 = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.6";
        vol4 = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.8";
        vol5 = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 1.0";
        volM = "wpctl set-mute @DEFAULT_AUDIO_SINK@ 1";
        volU = "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0";

        # Network Diagnostics
        pgoog = "ping google.com -c 3";

        # Editor Shorthand
        v = "nvim";
        clock = "tty-clock";
        ql = "quicklinks";
        sql-highlight = "bat --language=sql --style=plain";

        # Interactive Jump helper
        zi = "zoxide query -i --preview 'eza --tree --level 2 --color=always {}'";

        # Git Shorthand
        gs = "git status";
        ga = "git add";
        gc = "git commit -m";
        gp = "git push";
        gpl = "git pull";
        gst = "git stash";
        gsp = "git stash && git pull";
        gfo = "git fetch origin";
        gcheck = "git checkout";
        gadc = "git add -A && git diff --staged | wl-copy";
        ght = "gh-token";
      };

      # Inject modular shell helper scripts directly into .bashrc
      bashrcExtra = ''
        # Ensure Home Manager session variables and user PATH are available in non-login / SSH shells
        [[ -f /etc/profiles/per-user/$USER/etc/profile.d/hm-session-vars.sh ]] && . /etc/profiles/per-user/$USER/etc/profile.d/hm-session-vars.sh
        [[ -f ~/.profile ]] && . ~/.profile
        export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

        ${builtins.readFile ./shell/wayland.sh}     # Wayland clipboard helper (wlc)
        ${builtins.readFile ./shell/git.sh}         # Git workflow automations (gacp, gitignore, gwt)
        ${builtins.readFile ./shell/secrets.sh}     # SOPS secret extraction helper (gh-token)
        ${builtins.readFile ./shell/quicklinks.sh}   # Interactive fzf web launcher
        ${builtins.readFile ./shell/jump.sh}        # Directory jumper & interactive fuzzy navigation
        ${builtins.readFile ./shell/todo.sh}        # Todo.txt & tuxedo shortcuts and syntax highlighter
        ${builtins.readFile ./shell/interactive.sh} # Readline word deletion keybindings & fastfetch entry
      '';
    };
  };

  # Link fastfetch config
  home.file.".config/fastfetch/config.jsonc".source = ./config/fastfetch/config.jsonc;

  home.file.".ssh/config".enable = false;
  # Why: materialize ~/.ssh/config as a user-owned 0600 regular file rather than
  # a /nix/store symlink so OpenSSH accepts it inside user-namespace sandboxes
  # (where unmapped root appears as nobody:nogroup). Ordered after linkGeneration
  # so Home Manager removes any previous managed symlink first.
  home.activation.installSshConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${installSshConfig}/bin/install-ssh-config "${config.home.file.".ssh/config".source}"
  '';
}
