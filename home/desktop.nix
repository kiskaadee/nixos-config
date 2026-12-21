# 🎨 User Desktop & Graphical Applications
# GUI applications, Wayland capture tools, Alacritty, Firefox, DankSearch, and Niri/Zed dotfiles.

{ inputs, pkgs, ... }:

let
  # Declaratively compile local scripts as hermetic user utility packages
  bundleProject = pkgs.writeShellApplication {
    name = "bundle-project";
    runtimeInputs = with pkgs; [ eza ];
    text = ''
      exec ${pkgs.python3}/bin/python3 ${./scripts/bundle_project.py} "$@"
    '';
  };
  recordScript = pkgs.writeShellApplication {
    name = "record";
    runtimeInputs = with pkgs; [
      wf-recorder
      slurp
      niri
      jq
      wireplumber
      libnotify
      procps
      coreutils
      gnused
      gnugrep
      gawk
    ];
    text = builtins.readFile ./scripts/record.sh;
  };
in
{
  home.packages = with pkgs; [
    # Custom scripts
    bundleProject
    recordScript

    # Modern Web Browser
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default

    # AI Assistants & Desktop GUI
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-ide
    opencode-desktop

    # Graphical Applications & Editors
    anydesk
    zed-editor
    hoppscotch
    obsidian
    kdePackages.okular
    inkscape
    libreoffice
    mpv
    tauon
    gimp
    adw-gtk3
    system-config-printer
    simple-scan
    imagemagick
    eyed3
    ffmpeg
    mkvtoolnix

    # Wayland Clipboard, Screenshot & Screen Capture Utilities
    wl-clipboard
    grim
    slurp
    swappy
    libnotify
    wf-recorder
    obs-studio
  ];

  # GPU-Accelerated Terminal Emulator (Alacritty)
  programs.alacritty = {
    enable = true;
    settings = builtins.fromTOML (builtins.readFile ./config/alacritty/alacritty.toml);
  };

  # Firefox configuration with hardware acceleration
  programs.firefox = {
    enable = true;
    profiles.default = {
      settings = {
        "layers.acceleration.force-enabled" = true;
        "gfx.webrender.all" = true;
        "extensions.pocket.enabled" = false;
        "datareporting.healthreport.uploadEnabled" = false;
      };
    };
  };

  # Visual Studio Code declarative configuration
  programs.vscode = {
    enable = true;
    profiles.default = {
      extensions = with pkgs.vscode-extensions; [
        vscodevim.vim
      ];
    };
    argvSettings = {
      "enable-crash-reporter" = true;
      "password-store" = "gnome-libsecret";
    };
  };

  # Default file manager for directories (Dux Files)
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "inode/directory" = [ "dev.duxlabs.files.desktop" ];
    };
  };

  # GTK & Icon Theme Configuration
  gtk = {
    enable = true;
    iconTheme = {
      name = "Adwaita";
      package = pkgs.adwaita-icon-theme;
    };
  };

  # Declarative configuration files for Zed editor
  home.file.".config/zed/settings.json".source = ./config/zed/settings.json;
  home.file.".config/zed/themes".source = ./config/zed/themes;

  # Declarative configuration files for Niri window manager
  home.file.".config/niri/config.kdl".source = ./config/niri/config.kdl;
  home.file.".config/niri/custom.kdl".source = ./config/niri/custom.kdl;

  # Declarative configuration files for Antigravity IDE
  home.file.".antigravity-ide/User/settings.json".source = ./config/antigravity-ide/settings.json;
  home.file.".antigravity-ide/User/keybindings.json".source =
    ./config/antigravity-ide/keybindings.json;

  # Systemd user session target for Niri window manager

  systemd.user.targets.niri-session = {
    Unit = {
      Description = "Niri graphical session";
      Documentation = [ "man:systemd.special(7)" ];
      BindsTo = [ "graphical-session.target" ];
      Wants = [ "graphical-session-pre.target" ];
      After = [ "graphical-session-pre.target" ];
    };
  };

  # DankSearch - Fast Indexed Filesystem Search Service
  programs.dsearch = {
    enable = true;
    config = {
      listen_addr = "127.0.0.1:43654";
      max_file_bytes = 2097152;
      worker_count = 4;
      index_all_files = true;
      text_extensions = [
        ".txt"
        ".md"
        ".go"
        ".py"
        ".js"
        ".ts"
        ".jsx"
        ".tsx"
        ".json"
        ".yaml"
        ".yml"
        ".toml"
        ".html"
        ".css"
        ".rs"
        ".c"
        ".cpp"
        ".h"
        ".java"
        ".rb"
        ".php"
        ".sh"
        ".nix"
        ".kdl"
      ];
      index_paths = [
        {
          path = "/home/kiskaadee";
          max_depth = 5;
          exclude_hidden = true;
          extract_exif = true;
          exclude_dirs = [
            "node_modules"
            "bower_components"
            "__pycache__"
            "site-packages"
            "venv"
            ".venv"
            "target"
            "dist"
            "build"
            "vendor"
            ".cache"
          ];
        }
        {
          path = "/home/kiskaadee/Projects";
          max_depth = 6;
          exclude_hidden = true;
          extract_exif = false;
          exclude_dirs = [
            "node_modules"
            "bower_components"
            "__pycache__"
            "site-packages"
            "venv"
            ".venv"
            "target"
            "dist"
            "build"
            "vendor"
            ".cache"
            ".git"
            ".idea"
            ".vscode"
          ];
        }
        {
          path = "/home/kiskaadee/Config";
          max_depth = 6;
          exclude_hidden = false;
          extract_exif = false;
          merge_default_exclude_dirs = true;
          exclude_dirs = [ ".git" ];
        }
      ];
    };
  };
}
