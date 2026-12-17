# shellcheck shell=bash
# 🔐 Secret Extraction & Clipboard Utilities
# Sourced in .bashrc to provide quick, safe extraction of SOPS-managed secrets into the Wayland clipboard.

# 1. gh-token: Extracts the GitHub repository token from ~/Config/secrets.yaml directly into the Wayland clipboard.
# Uses 'sops -d --extract' to decrypt only the required key in memory without persisting plaintext to disk.
# Uses 'wl-copy -n --sensitive' to strip trailing newlines and flag the content as sensitive for clipboard managers.
gh-token() {
    local secrets_file="${CONFIG_SECRETS_FILE:-$HOME/Config/secrets.yaml}"

    if ! command -v sops >/dev/null 2>&1; then
        echo "Error: 'sops' is not installed or not in PATH." >&2
        return 1
    fi

    if ! command -v wl-copy >/dev/null 2>&1; then
        echo "Error: 'wl-copy' is not installed or not in PATH." >&2
        return 1
    fi

    if [[ ! -f "$secrets_file" ]]; then
        echo "Error: Secrets file not found at '$secrets_file'." >&2
        return 1
    fi

    local token
    token=$(sops -d --extract '["github"]["gh_repo_token"]' "$secrets_file" 2>/dev/null)
    local status=$?

    if [[ $status -ne 0 || -z "$token" ]]; then
        echo "Error: Failed to extract 'github.gh_repo_token' from sops." >&2
        return 1
    fi

    printf "%s" "$token" | wl-copy -n --sensitive
    unset token

    echo "GitHub repo token copied to clipboard (marked sensitive)."
}


flarectl() {
    local secrets_file="${CONFIG_SECRETS_FILE:-$HOME/Config/secrets.yaml}"
    if [[ -f "$secrets_file" ]] && command -v sops >/dev/null 2>&1; then
        CF_API_TOKEN=$(sops -d --extract '["cloudflare"]["api_token"]' "$secrets_file" 2>/dev/null) \
        CF_ACCOUNT_ID=$(sops -d --extract '["cloudflare"]["account_id"]' "$secrets_file" 2>/dev/null) \
        command flarectl "$@"
    else
        command flarectl "$@"
    fi
}

hostinger() {
    local secrets_file="${CONFIG_SECRETS_FILE:-$HOME/Config/secrets.yaml}"
    if [[ -f "$secrets_file" ]] && command -v sops >/dev/null 2>&1; then
        HOSTINGER_API_TOKEN=$(sops -d --extract '["hostinger"]["api_token"]' "$secrets_file" 2>/dev/null) \
        command hostinger "$@"
    else
        command hostinger "$@"
    fi
}

# 4. _get_nix_gh_token: Extracts and caches the GitHub repo token in memory for Nix invocations.
# Decrypts only on first use and caches in the shell session variable __NIX_GH_TOKEN to avoid repeated SOPS latency.
_get_nix_gh_token() {
    local secrets_file="${CONFIG_SECRETS_FILE:-$HOME/Config/secrets.yaml}"
    if [[ -z "${__NIX_GH_TOKEN:-}" ]] && [[ -f "$secrets_file" ]] && command -v sops >/dev/null 2>&1; then
        __NIX_GH_TOKEN=$(sops -d --extract '["github"]["gh_repo_token"]' "$secrets_file" 2>/dev/null) || true
    fi
    printf "%s" "${__NIX_GH_TOKEN:-}"
}
