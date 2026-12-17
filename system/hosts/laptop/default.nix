# 💻 Laptop System Configuration Entrypoint
# Composes the system modules for the mobile workstation.

{ ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../core.nix
    ../../hardware.nix
    ../../desktop.nix
  ];

  # Host identity
  networking.hostName = "laptop";

  # Fingerprint reader daemon (laptop hardware only)
  services.fprintd.enable = true;
}
