# 🌐 Workstation Networking & Remote Access

This document details network management, OpenSSH client infrastructure, and remote workstation accessibility.

---

## 1. Local Network Stack: NetworkManager

The workstation manages network interfaces, Wi-Fi connections, and DNS via **NetworkManager** declared in [`system/core.nix`](../system/core.nix) (with per-host `networking.hostName` set in [`system/default.nix`](../system/default.nix) for `"laptop"` and [`system/hosts/desktop/default.nix`](../system/hosts/desktop/default.nix) for `"desktop"`):

```nix
networking.networkmanager.enable = true;
```

### Essential CLI Operations
```bash
# Scan available Wi-Fi networks
nmcli dev wifi list

# Connect to a Wi-Fi network
nmcli dev wifi connect "SSID_NAME" password "PASSPHRASE"

# Check active connections
nmcli con show --active

# Monitor network device status
nmcli device status
```

---

## 2. Workstation Remote Access: OpenSSH Daemon

Local SSH access is enabled in `system/core.nix` with strict security defaults:

```nix
services.openssh = {
  enable = true;
  ports = [ 22 ];
  settings.PermitRootLogin = "no";
};
```

Additionally, [`system/core.nix`](../system/core.nix) configures a NetworkManager dispatcher script (`nixos-fw-home` chain) that dynamically accepts incoming traffic on the Wi-Fi interface only when connected to the trusted home SSID (`VICTORIA`) and restores the strict default firewall otherwise.

> [!NOTE]
> The local OpenSSH daemon is an interactive workstation tool (for remote terminal sessions, LAN editor attachments, and file transfers). It is **not** server infrastructure.

---

## 3. SSH Client Profiles

SSH client connections are declaratively managed by Home Manager in [`home/shell.nix`](../home/shell.nix) with `enableDefaultConfig = false` and keepalive defaults (`ServerAliveInterval = 15`, `ServerAliveCountMax = 3`).

### Defined Host Blocks
| Host Alias | Destination | Port | User | Scope / Use Case |
| :--- | :--- | :--- | :--- | :--- |
| **`laptop`** | `192.168.1.32` | 22 | `kiskaadee` | Shared: LAN SSH access to the laptop workstation. |
| **`webos-tv`** | `192.168.1.11` | 9922 | `prisoner` | Shared: WebOS developer SSH (`~/.ssh/webos_rsa`). |
| **`phone`** | `192.168.1.46` | 8022 | `u0_a56` | Shared: Termux SFTP/SSH (`~/.ssh/id_ed25519`). |
| **`tablet`** | `192.168.1.5` | 8022 | `u0_a259` | Shared: Termux SFTP/SSH (`~/.ssh/id_ed25519`). |
| **`server-local`** | `192.168.1.36` | 22 | `operator` | `laptop` only (`hostName != "desktop"`): LAN homelab server SSH. |
| **`server-remote`** | `roadtotech.me` | 2222 | `operator` | `laptop` only (`hostName != "desktop"`): Remote homelab server SSH. |
| **`gitea.roadtotech.me`** | `gitea.roadtotech.me` | 2223 | `git` | `laptop` only (`hostName != "desktop"`): Sovereign Gitea SSH remote. |

---

## 4. Bluetooth & Peripheral Networking

Bluetooth hardware support and audio integration are managed in `system/hardware.nix`:

```bash
# Open interactive Bluetooth controller
bluetoothctl

# Common pairing sequence:
# power on
# scan on
# pair <MAC>
# connect <MAC>
# trust <MAC>
```
