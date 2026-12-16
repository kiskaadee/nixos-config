# 🔐 Secrets Management (SOPS + age)

This document explains how workstation secrets are encrypted with `sops` and `age`, decrypted on demand in memory by shell wrappers, and isolated from autonomous agents.

---

## 1. Workstation Secrets Architecture

Workstation credentials use **on-demand, process-scoped in-memory decryption** (`sops -d --extract`) rather than boot-time filesystem mounts (`sops-nix` is intentionally omitted):

| Attribute | Operator Secrets ([`secrets.yaml`](../secrets.yaml)) | Autonomous Agent Secrets ([`anne-secrets.yaml`](../anne-secrets.yaml)) |
| :--- | :--- | :--- |
| **Scope** | Personal operator tokens (Cloudflare, Hostinger, GitHub) | Scoped forge/automation credentials for isolated agent runs |
| **Recipients ([`.sops.yaml`](../.sops.yaml))** | `*laptop` | `*laptop` + `*anne` |
| **Decryption Model** | On-demand in-memory extraction via [`home/shell/secrets.sh`](../home/shell/secrets.sh) | Multi-recipient decryption with `*anne` or `*laptop` identity |
| **Key Identity** | Personal age key (`~/.config/sops/age/keys.txt`) | Dedicated agent age key (`anne_keys.txt`) or operator key |
| **Daemon Overhead** | **Zero** (`sops-nix` intentionally omitted) | **Zero** |

---

## 2. Workstation Operator Secrets ([`secrets.yaml`](../secrets.yaml))

Operator CLI tools (such as `flarectl`, `hostinger`, and `nix` GitHub token injection) read encrypted keys from `~/Config/secrets.yaml`:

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

### Process-Scoped In-Memory Decryption
Rather than exporting tokens into global interactive shells or writing plaintext config files to disk, shell wrappers in [`home/shell/secrets.sh`](../home/shell/secrets.sh) extract credentials into the child process environment on demand:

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
* **Isolation**: Environment variables exist only for the life of the wrapped command (`flarectl "$@"`, `hostinger "$@"`) and do not persist in the parent interactive shell.
* **Nix GitHub Token Injection**: [`home/shell/interactive.sh`](../home/shell/interactive.sh) wraps `nix` to fetch `github.gh_repo_token` via `_get_nix_gh_token` and pass `NIX_CONFIG="access-tokens = github.com=..."` per invocation.

---

## 3. Autonomous Agent Secrets ([`anne-secrets.yaml`](../anne-secrets.yaml))

To prevent autonomous agents from accessing personal operator tokens (Cloudflare, Hostinger, personal GitHub), agent credentials live in a dedicated secret file:

```yaml
# anne-secrets.yaml (encrypted for both *laptop and *anne)
gitea:
  token: "..."
github:
  token: "..."
```

* **Multi-Recipient Encryption**: Encrypted for both `*laptop` (`keys.txt`) and `*anne` (`anne_keys.txt`).
* **Operator Convenience**: The workstation operator can view and edit `anne-secrets.yaml` seamlessly using `sops anne-secrets.yaml` without switching keys.
* **Cryptographic Firewall**: When running in an isolated container or subagent environment with only `anne_keys.txt`, the agent physically cannot decrypt [`secrets.yaml`](../secrets.yaml).

---

## 4. Editing & Rotating Workstation Secrets

```bash
cd ~/Config
sops secrets.yaml
```

SOPS detects your personal identity in `~/.config/sops/age/keys.txt`, decrypts the file in memory, and opens `$EDITOR` (Neovim). Upon saving and exiting, SOPS re-encrypts the file using the public keys defined in [`.sops.yaml`](../.sops.yaml).

---

## 5. Backing Up & Restoring the Operator Age Key

Your operator age key is the cryptographic identity for managing encrypted workstation secrets:

```bash
# Location:
~/.config/sops/age/keys.txt

# File format:
# public key: age1...
AGE-SECRET-KEY-1...
```

Store this key securely in a password manager (e.g., Bitwarden). If re-installing a workstation, restore this file with mode `0600` before editing or decrypting `secrets.yaml`.
