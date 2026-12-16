# Desktop Host (`system/hosts/desktop`)

## Overview
Host-specific NixOS composition and generated hardware declaration for the `desktop` workstation target (`nixosConfigurations.desktop`). Composes the shared system layers (`core.nix`, `hardware.nix`, `desktop.nix`) with desktop-specific hostname, graphics acceleration, AMD/LVM kernel modules, and filesystem mounts.

## Interface
- `[default.nix:imports]` NixOS module (`{ lib, ... }`) importing `./hardware-configuration.nix`, `../../core.nix`, `../../hardware.nix`, and `../../desktop.nix`.
- `[default.nix:networking.hostName]` Overrides `networking.hostName` with `lib.mkForce "desktop"`.
- `[default.nix:hardware.graphics]` Sets `hardware.graphics.enable = true` and `hardware.graphics.enable32Bit = true`.
- `[hardware-configuration.nix:imports]` NixOS module (`{ config, lib, pkgs, modulesPath, ... }`) importing `(modulesPath + "/installer/scan/not-detected.nix")`.
- `[hardware-configuration.nix:boot.initrd.availableKernelModules]` Sets `[ "nvme" "xhci_pci" "thunderbolt" "usbhid" ]`.
- `[hardware-configuration.nix:boot.initrd.kernelModules]` Sets `[ "dm-snapshot" ]`.
- `[hardware-configuration.nix:boot.kernelModules]` Sets `[ "kvm-amd" ]` and `[hardware-configuration.nix:boot.extraModulePackages]` sets `[ ]`.
- `[hardware-configuration.nix:fileSystems."/"]` Declares `ext4` mount on `/dev/mapper/nixos_vg-root`.
- `[hardware-configuration.nix:fileSystems."/boot"]` Declares `vfat` mount on `/dev/disk/by-uuid/66E6-7442` with options `[ "fmask=0022" "dmask=0022" ]`.
- `[hardware-configuration.nix:fileSystems."/media"]` Declares `ext4` mount on `/dev/mapper/nixos_vg-media`.
- `[hardware-configuration.nix:fileSystems."/home"]` Declares `ext4` mount on `/dev/mapper/nixos_vg-home`.
- `[hardware-configuration.nix:swapDevices]` Sets `[ ]`.
- `[hardware-configuration.nix:nixpkgs.hostPlatform]` Sets `lib.mkDefault "x86_64-linux"`.
- `[hardware-configuration.nix:hardware.cpu.amd.updateMicrocode]` Sets `lib.mkDefault config.hardware.enableRedistributableFirmware`.

## Invariants
- `[default.nix:networking.hostName]` Hostname is forcibly pinned to `"desktop"` via `lib.mkForce`, overriding lower-priority definitions from shared `../../core.nix`.
- `[hardware-configuration.nix:fileSystems."/"]` Root filesystem requires LVM logical volume `/dev/mapper/nixos_vg-root` formatted as `ext4`.
- `[hardware-configuration.nix:fileSystems."/boot"]` Boot filesystem requires `/dev/disk/by-uuid/66E6-7442` formatted as `vfat` with `fmask=0022` and `dmask=0022`.
- `[hardware-configuration.nix:fileSystems."/media"]` Media filesystem requires `/dev/mapper/nixos_vg-media` formatted as `ext4`.
- `[hardware-configuration.nix:fileSystems."/home"]` Home filesystem requires `/dev/mapper/nixos_vg-home` formatted as `ext4`.
- `[hardware-configuration.nix:swapDevices]` Swap devices remain explicitly empty (`[ ]`).
- `[hardware-configuration.nix:nixpkgs.hostPlatform]` Host platform defaults to `"x86_64-linux"` via `lib.mkDefault`.
- `[hardware-configuration.nix:hardware.cpu.amd.updateMicrocode]` AMD microcode updates default via `lib.mkDefault` to `config.hardware.enableRedistributableFirmware`.

## Side Effects
- `[default.nix:networking.hostName]` Configures the host networking identity to `"desktop"`.
- `[default.nix:hardware.graphics]` Enables hardware graphics acceleration (`enable = true`) and 32-bit graphics support (`enable32Bit = true`).
- `[hardware-configuration.nix:boot.initrd.availableKernelModules]` Includes `nvme`, `xhci_pci`, `thunderbolt`, and `usbhid` in the initrd image.
- `[hardware-configuration.nix:boot.initrd.kernelModules]` Loads `dm-snapshot` during initrd boot; `[hardware-configuration.nix:boot.kernelModules]` loads `kvm-amd` in the booted kernel.
- `[hardware-configuration.nix:fileSystems."/"]`, `[hardware-configuration.nix:fileSystems."/boot"]`, `[hardware-configuration.nix:fileSystems."/media"]`, and `[hardware-configuration.nix:fileSystems."/home"]` Mount the declared LVM/UUID block devices at `/`, `/boot`, `/media`, and `/home`.
- `[hardware-configuration.nix:hardware.cpu.amd.updateMicrocode]` Applies AMD CPU microcode updates when redistributable firmware is enabled.

## Verification
- Run: `nix flake check`
- Dry-build desktop host: `nix build .#nixosConfigurations.desktop.config.system.build.toplevel --no-link`
