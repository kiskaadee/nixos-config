# 🔋 Machine Services, Hardware & Peripherals
# Manages audio (PipeWire), power daemons, Bluetooth, printing, scanning, and container virtualization.

{ pkgs, ... }:

{
  # Sound daemon configuration (PipeWire backend with PulseAudio emulation)
  services.pipewire = {
    enable = true;
    pulse.enable = true;
  };

  # 🔋 Power & Battery Management
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # Backlight brightness control utility
  environment.systemPackages = with pkgs; [
    brightnessctl
  ];

  # 📶 Bluetooth Configuration
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;

  # 🖨️ Printing & Scanning (Epson drivers & Avahi network discovery)
  services.printing = {
    enable = true;
    drivers = with pkgs; [
      epson-escpr
      epson-escpr2
      gutenprint
      gutenprintBin
    ];
  };

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  hardware.sane = {
    enable = true;
    extraBackends = [
      (pkgs.epsonscan2.override {
        withNonFreePlugins = true;
      })
      pkgs.sane-airscan
    ];
  };

  # 💾 Removable Storage & Disk Management (USB / external drives via Polkit)
  services.udisks2.enable = true;

  # 🐳 Virtualisation / Docker container daemon
  virtualisation.docker.enable = true;
}
