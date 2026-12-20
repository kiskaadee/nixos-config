#!/usr/bin/env bash
# 🌐 Cloudflare DDNS Quick Updater for roadtotech.me

set -euo pipefail

ZONE="roadtotech.me"
TARGET_RECORDS=("roadtotech.me" "mail.roadtotech.me" "ssh.roadtotech.me")

show_help() {
  cat << 'EOF'
Usage: cf-ddns [OPTIONS] [IPV4]

Sync Cloudflare A records for roadtotech.me to the current public WAN IPv4 (or IPV4).

Options:
  -h, --help    Show this help message and exit

Arguments:
  IPV4          Optional IPv4 address override (default: auto-detect public WAN IP)

Environment:
  CF_API_TOKEN  Cloudflare API token (fallback: SOPS ~/Config/secrets.yaml)
  CF_ACCOUNT_ID Cloudflare account ID (fallback: SOPS ~/Config/secrets.yaml)

Examples:
  cf-ddns
  cf-ddns 203.0.113.10
EOF
}

NEW_IP=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      show_help
      exit 0
      ;;
    --)
      shift
      break
      ;;
    -*)
      echo "Error: Unknown option '$1'" >&2
      show_help >&2
      exit 1
      ;;
    *)
      if [[ -n "$NEW_IP" ]]; then
        echo "Error: Unexpected argument '$1'" >&2
        exit 1
      fi
      NEW_IP="$1"
      shift
      ;;
  esac
done

if [[ $# -gt 0 ]]; then
  if [[ -n "$NEW_IP" || $# -gt 1 ]]; then
    echo "Error: Unexpected argument '$1'" >&2
    exit 1
  fi
  NEW_IP="$1"
fi

# 1. Load Cloudflare credentials via SOPS if not already present in environment
if [[ -z "${CF_API_TOKEN:-}" ]]; then
  secrets_file="${CONFIG_SECRETS_FILE:-${HOME}/Config/secrets.yaml}"
  if [[ -f "${secrets_file}" ]] && command -v sops >/dev/null 2>&1; then
    CF_API_TOKEN="$(sops -d --extract '["cloudflare"]["api_token"]' "${secrets_file}")"
    export CF_API_TOKEN
    CF_ACCOUNT_ID="$(sops -d --extract '["cloudflare"]["account_id"]' "${secrets_file}")"
    export CF_ACCOUNT_ID
  fi
fi

if [[ -z "${CF_API_TOKEN:-}" ]]; then
  echo "Error: CF_API_TOKEN is not set and could not be extracted from secrets.yaml." >&2
  exit 1
fi

# 2. Determine target public WAN IP
if [[ -n "${NEW_IP}" ]]; then
  echo "Using manually specified IP: ${NEW_IP}"
else
  echo "Detecting current public WAN IP..."
  NEW_IP="$(curl -s --max-time 5 https://api.ipify.org || curl -s --max-time 5 https://icanhazip.com || true)"
  NEW_IP="$(echo "${NEW_IP}" | tr -d '[:space:]')"
  echo "Detected WAN IP: ${NEW_IP}"
fi

# Validate IPv4 format
if [[ ! "${NEW_IP}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
  echo "Error: Invalid IPv4 address '${NEW_IP}'" >&2
  exit 1
fi

# 3. Query Cloudflare for existing records
echo "Fetching active DNS records for ${ZONE}..."
DNS_JSON="$(flarectl --json dns list --zone "${ZONE}")"

# 4. Iterate and update target A records
UPDATED=0
for RECORD_NAME in "${TARGET_RECORDS[@]}"; do
  RECORD_INFO="$(echo "${DNS_JSON}" | jq -r --arg name "${RECORD_NAME}" '.[] | select(.Name == $name and .Type == "A")')"

  if [[ -z "${RECORD_INFO}" ]]; then
    echo "Warning: Record '${RECORD_NAME}' (Type A) not found in zone ${ZONE}." >&2
    continue
  fi

  RECORD_ID="$(echo "${RECORD_INFO}" | jq -r '.ID')"
  CURRENT_IP="$(echo "${RECORD_INFO}" | jq -r '.Content')"
  CURRENT_PROXIED="$(echo "${RECORD_INFO}" | jq -r '.Proxied')"
  CURRENT_TTL="$(echo "${RECORD_INFO}" | jq -r '.TTL')"

  if [[ "${CURRENT_IP}" == "${NEW_IP}" ]]; then
    echo "✓ ${RECORD_NAME} is already up to date (${CURRENT_IP}, proxied=${CURRENT_PROXIED})."
  else
    UPDATE_ARGS=(
      dns update
      --zone "${ZONE}"
      --id "${RECORD_ID}"
      --content "${NEW_IP}"
    )
    if [[ "${CURRENT_TTL}" =~ ^[0-9]+$ && "${CURRENT_TTL}" -gt 0 ]]; then
      UPDATE_ARGS+=(--ttl "${CURRENT_TTL}")
    fi
    if [[ "${CURRENT_PROXIED}" == "true" ]]; then
      UPDATE_ARGS+=(--proxy)
    fi
    echo "Updating ${RECORD_NAME}: ${CURRENT_IP} -> ${NEW_IP} (proxied=${CURRENT_PROXIED}, ttl=${CURRENT_TTL})..."
    flarectl "${UPDATE_ARGS[@]}"
    echo "✓ ${RECORD_NAME} updated successfully."
    UPDATED=1
  fi
done

# 5. Verification
if [[ "${UPDATED}" -eq 1 ]]; then
  echo "Verifying resolution on Cloudflare nameservers..."
  sleep 2
  RESOLVED_IP="$(dig @pam.ns.cloudflare.com "${ZONE}" +short | tail -n1)"
  echo "Authoritative pam.ns.cloudflare.com resolves ${ZONE} -> ${RESOLVED_IP}"
fi

echo "Done."
