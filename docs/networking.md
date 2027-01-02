# 🌐 Workstation Networking & Remote Access

This document details network management, OpenSSH client infrastructure, and remote workstation accessibility.

---

## 1. Local Network Stack: NetworkManager

The workstation manages network interfaces, Wi-Fi connections, and DNS via **NetworkManager** declared in [`system/core.nix`](../system/core.nix) (with per-host `networking.hostName` set in [`system/hosts/laptop/default.nix`](../system/hosts/laptop/default.nix) for `"laptop"` and [`system/hosts/desktop/default.nix`](../system/hosts/desktop/default.nix) for `"desktop"`):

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

> [!NOTE]
> The local OpenSSH daemon is an interactive workstation tool (for remote terminal sessions, LAN editor attachments, and file transfers). It is **not** server infrastructure.

---

## 3. SSH Client Profiles

SSH client connections are declaratively managed by Home Manager in [`home/shell.nix`](../home/shell.nix) with `enableDefaultConfig = false` and keepalive defaults (`ServerAliveInterval = 15`, `ServerAliveCountMax = 3`).

> [!NOTE]
> `~/.ssh/config` is materialized atomically as a user-owned `0600` regular file on activation (`home.activation.installSshConfig` via [`home/activation/install-ssh-config.sh`](../home/activation/install-ssh-config.sh)) rather than a `/nix/store` symlink so OpenSSH accepts it inside user-namespace sandboxes. It is overwritten on every `nixos-rebuild switch`; manual edits are not preserved.

### Defined Host Blocks
| Host Alias | Destination | Port | User | Scope / Use Case |
| :--- | :--- | :--- | :--- | :--- |
| **`laptop`** | `192.168.1.32` | 22 | `kiskaadee` | Shared: LAN SSH access to the laptop workstation. |
| **`desktop`** | `192.168.1.36` | 22 | `kiskaadee` | Shared: LAN SSH access to the desktop workstation. |
| **`webos-tv`** | `192.168.1.11` | 9922 | `prisoner` | Shared: WebOS developer SSH (`~/.ssh/webos_rsa`). |
| **`phone`** | `192.168.1.46` | 8022 | `u0_a56` | Shared: Termux SFTP/SSH (`~/.ssh/id_ed25519`). |
| **`tablet`** | `192.168.1.5` | 8022 | `u0_a259` | Shared: Termux SFTP/SSH (`~/.ssh/id_ed25519`). |
| **`server-remote`** | `ssh.roadtotech.me` | 2222 | — | `laptop` only (`hostName == "laptop"`): Remote SSH (DNS-only `A` record, bypasses Cloudflare proxy). |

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
