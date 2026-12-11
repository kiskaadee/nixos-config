# 🖥️ Desktop System Configuration Entrypoint
# Composes shared workstation modules for the desktop host (AMD Ryzen 7 255 / Radeon 780M + LVM).

{ lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../core.nix
    ../../hardware.nix
    ../../desktop.nix
  ];

  # Host identity
  networking.hostName = lib.mkForce "desktop";

  # AMD Radeon 780M (amdgpu) hardware graphics acceleration (Mesa / Vulkan)
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
}
