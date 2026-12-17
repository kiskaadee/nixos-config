# 🔐 Secrets Management (SOPS + age)

This document explains how workstation secrets are encrypted with `sops` and `age` and decrypted on demand in memory by shell wrappers and utilities.

---

## 1. Workstation Secrets Architecture

Workstation credentials use **on-demand, process-scoped in-memory decryption** (`sops -d --extract`) rather than boot-time filesystem mounts (`sops-nix` is intentionally omitted):

| Attribute | Operator Secrets ([`secrets.yaml`](../secrets.yaml)) |
| :--- | :--- |
| **Scope** | Personal operator tokens (Cloudflare, Hostinger, GitHub) |
| **Recipients ([`.sops.yaml`](../.sops.yaml))** | `*laptop` |
| **Decryption Model** | On-demand in-memory extraction via [`home/shell/secrets.sh`](../home/shell/secrets.sh) and [`home/scripts/gh-check-token.sh`](../home/scripts/gh-check-token.sh) |
| **Key Identity** | Personal age key (`~/.config/sops/age/keys.txt`) |
| **Daemon Overhead** | **Zero** (`sops-nix` intentionally omitted) |

---

## 2. Workstation Operator Secrets ([`secrets.yaml`](../secrets.yaml))

Operator CLI tools (`flarectl`, `hostinger`, `nix` GitHub token injection, `gh-token`, and `gh-check-token`) read encrypted keys from `~/Config/secrets.yaml` (overrideable via `CONFIG_SECRETS_FILE` in `gh-token`, `_get_nix_gh_token`, and `gh-check-token`):

```yaml
# secrets.yaml (encrypted with operator age key)
cloudflare:
  api_token: "..."
  account_id: "..."

hostinger:
  api_token: "..."

github:
  gh_repo_token: "..."
```

### Process-Scoped In-Memory Decryption & Tooling
Rather than exporting tokens into global interactive shells or writing plaintext config files to disk, shell wrappers in [`home/shell/secrets.sh`](../home/shell/secrets.sh) and standalone scripts extract credentials on demand:

```bash
# Example: flarectl wrapper in home/shell/secrets.sh
flarectl() {
    local secrets_file="$HOME/Config/secrets.yaml"
    if [[ -f "$secrets_file" ]] && command -v sops >/dev/null 2>&1; then
        CF_API_TOKEN=$(sops -d --extract '["cloudflare"]["api_token"]' "$secrets_file" 2>/dev/null) \
        CF_ACCOUNT_ID=$(sops -d --extract '["cloudflare"]["account_id"]' "$secrets_file" 2>/dev/null) \
        command flarectl "$@"
    else
        command flarectl "$@"
    fi
}
```

* **Security**: Decryption occurs strictly in RAM (~17ms overhead).
* **Isolation**: Environment variables (`CF_API_TOKEN`, `CF_ACCOUNT_ID`, `HOSTINGER_API_TOKEN`) exist only for the life of the wrapped command (`flarectl "$@"`, `hostinger "$@"`) and do not persist in the parent interactive shell.
* **Nix GitHub Token Injection**: [`home/shell/interactive.sh`](../home/shell/interactive.sh) wraps `nix` to fetch `github.gh_repo_token` via `_get_nix_gh_token` and pass `NIX_CONFIG="access-tokens = github.com=..."` per invocation.
* **Clipboard Extraction (`gh-token` / `ght`)**: Decrypts `["github"]["gh_repo_token"]` into the Wayland clipboard via `wl-copy -n --sensitive` without printing the token or leaving it on disk.
* **Token Inspection (`gh-check-token`)**: [`home/scripts/gh-check-token.sh`](../home/scripts/gh-check-token.sh) accepts dot-separated SOPS keys (`-k github.gh_repo_token`) and file overrides (`-f`), defaulting to `~/Config/secrets.yaml`, and passes the Bearer header via `curl -K <(...)` so tokens never appear in `ps`.

---

## 3. Editing & Rotating Workstation Secrets

```bash
cd ~/Config
sops secrets.yaml
```

SOPS detects your personal identity in `~/.config/sops/age/keys.txt`, decrypts the file in memory, and opens `$EDITOR` (Neovim). Upon saving and exiting, SOPS re-encrypts the file using the public key defined in [`.sops.yaml`](../.sops.yaml).

---

## 4. Backing Up & Restoring the Operator Age Key

Your operator age key is the cryptographic identity for managing encrypted workstation secrets:

```bash
# Location:
~/.config/sops/age/keys.txt

# File format:
# public key: age1...
AGE-SECRET-KEY-1...
```

Store this key securely in a password manager (e.g., Bitwarden). If re-installing a workstation, restore this file with mode `0600` before editing or decrypting `secrets.yaml`.
