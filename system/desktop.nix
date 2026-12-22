# 🎨 System Desktop Environment & Graphical Stack
# Niri window manager, DankMaterialShell (DMS), greetd login, fonts, and Wayland session flags.

{ pkgs, inputs, ... }:

{
  # Graphical Compositor (Niri window manager)
  programs.niri.enable = true;

  # DankMaterialShell / Dux shell daemon
  programs.dux-shell = {
    enable = true;
    package = inputs.dms.packages.${pkgs.stdenv.hostPlatform.system}.default;
    systemd.enable = true;
    systemd.restartIfChanged = true;
  };

  # DMS Greeter (dank-greeter + greetd)
  programs.dms-greeter = {
    enable = true;
    compositor.name = "niri";
    configHome = "/home/kiskaadee";
  };

  # DankCalendar Daemon & UI
  programs.dank-calendar = {
    enable = true;
    systemd.enable = true;
    systemd.target = "graphical-session.target";
  };

  # Dux Files (Wayland file manager + FileChooser portal)
  programs.dux-files = {
    enable = true;
    portal.enable = true;
  };

  xdg.portal.config.niri."org.freedesktop.impl.portal.FileChooser" = [ "dfiles" ];

  # Virtual filesystem support for dux-files (SFTP, SMB, MTP, Trash, network locations)
  services.gvfs.enable = true;

  # Greetd base service configuration
  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        user = "kiskaadee";
      };
    };
  };

  # Unlock GNOME Keyring on login via greetd
  security.pam.services.greetd.enableGnomeKeyring = true;

  # Clean boot configuration for the greeter (suppresses tty1 diagnostic messages)
  systemd.services.greetd.serviceConfig = {
    Type = "idle";
    StandardInput = "tty";
    StandardOutput = "tty";
    StandardError = "journal";
    TTYReset = true;
    TTYVHangup = true;
    TTYVTDisallocate = true;
  };

  # System-wide typography & fonts
  fonts.packages = with pkgs; [
    open-sans
    inter
    nerd-fonts.fira-code
    nerd-fonts.jetbrains-mono
    nerd-fonts.roboto-mono
  ];

  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      monospace = [ "RobotoMono Nerd Font" ];
      sansSerif = [ "Open Sans" ];
    };
  };

  # Wayland & Desktop Integration session flags
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    QT_QPA_PLATFORMTHEME = "xdgdesktopportal";
  };
}
