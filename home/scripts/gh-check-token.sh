#!/usr/bin/env bash
# 🔐 GitHub Token Status, Scope & Expiration Checker
# Verifies a GitHub PAT via /user without exposing the token in ps or stdout.
# Resolves tokens from SOPS dot-keys (default: ~/Config/secrets.yaml github.gh_repo_token),
# piped stdin, GH_TOKEN / GITHUB_TOKEN, or an explicit positional argument.

set -euo pipefail

DEFAULT_SOPS_FILE="${CONFIG_SECRETS_FILE:-$HOME/Config/secrets.yaml}"
DEFAULT_SOPS_KEY="github.gh_repo_token"
API_URL="${GH_API_URL:-https://api.github.com/user}"

show_help() {
  cat << 'EOF'
Usage: gh-check-token [OPTIONS] [TOKEN]

Check whether a GitHub token is valid, expired, and inspect its OAuth scopes
and rate limit via https://api.github.com/user.

Options:
  -k, --key, --sops <dot.path>            SOPS dot-separated key path
                                          (default: github.gh_repo_token)
  -f, --file, --sops-file, --sops-path <path>
                                          SOPS secrets YAML file
                                          (default: $CONFIG_SECRETS_FILE or ~/Config/secrets.yaml)
  -h, --help                              Show this help message and exit

Token Resolution Precedence:
  1. Explicit SOPS flags (-k/--key or -f/--file)
  2. Positional [TOKEN] argument (warns: visible to ps and shell history)
  3. Piped stdin (e.g. sops ... | gh-check-token)
  4. Environment variables (GH_TOKEN, then GITHUB_TOKEN)
  5. Default SOPS fallback (~/Config/secrets.yaml -> github.gh_repo_token)

Examples:
  gh-check-token
  gh-check-token -k github.gh_login_token
  gh-check-token -f ~/Config/anne-secrets.yaml -k github.token
  printf '%s\n' "$GH_TOKEN" | gh-check-token
  GH_TOKEN=... gh-check-token
EOF
}

build_sops_extract() {
  local dot_key="$1"
  if [[ -z "$dot_key" || "$dot_key" == .* || "$dot_key" == *. || "$dot_key" == *..* ]]; then
    echo "Error: Invalid SOPS key path '$dot_key' (expected dot-separated keys, e.g. github.gh_repo_token)." >&2
    return 2
  fi

  local -a parts=()
  IFS='.' read -r -a parts <<< "$dot_key"

  local expr="" seg
  for seg in "${parts[@]}"; do
    if [[ ! "$seg" =~ ^[A-Za-z0-9_-]+$ ]]; then
      echo "Error: Invalid SOPS key segment '$seg' in '$dot_key'." >&2
      return 2
    fi
    expr+="[\"${seg}\"]"
  done

  printf '%s' "$expr"
}

extract_from_sops() {
  local file_path="$1"
  local dot_key="$2"

  if [[ ! -f "$file_path" ]]; then
    echo "Error: SOPS secrets file not found at '$file_path'." >&2
    return 1
  fi

  if ! command -v sops >/dev/null 2>&1; then
    echo "Error: 'sops' is not installed or not in PATH." >&2
    return 1
  fi

  local extract_expr
  extract_expr=$(build_sops_extract "$dot_key")

  local extracted=""
  if ! extracted=$(sops -d --extract "$extract_expr" "$file_path" 2>/dev/null) || [[ -z "$extracted" ]]; then
    echo "Error: Failed to extract '$dot_key' from '$file_path'." >&2
    return 1
  fi

  printf '%s' "$extracted"
}

sops_key="$DEFAULT_SOPS_KEY"
sops_file="$DEFAULT_SOPS_FILE"
sops_requested=0
positional_token=""
positional_set=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -k|--key|--sops)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "Error: $1 requires a dot-separated key path argument." >&2
        exit 2
      fi
      sops_key="$2"
      sops_requested=1
      shift 2
      ;;
    -f|--file|--sops-file|--sops-path)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "Error: $1 requires a file path argument." >&2
        exit 2
      fi
      sops_file="$2"
      sops_requested=1
      shift 2
      ;;
    -h|--help)
      show_help
      exit 0
      ;;
    --)
      shift
      if [[ $# -gt 0 ]]; then
        if [[ "$positional_set" -eq 1 || $# -gt 1 ]]; then
          echo "Error: Expected at most one positional token argument." >&2
          exit 2
        fi
        positional_token="$1"
        positional_set=1
      fi
      break
      ;;
    -*)
      echo "Error: Unknown option '$1'." >&2
      show_help >&2
      exit 2
      ;;
    *)
      if [[ "$positional_set" -eq 1 ]]; then
        echo "Error: Expected at most one positional token argument." >&2
        exit 2
      fi
      positional_token="$1"
      positional_set=1
      shift
      ;;
  esac
done

if [[ "$sops_requested" -eq 1 && "$positional_set" -eq 1 ]]; then
  echo "Error: Cannot combine SOPS flags (-k/-f) with a positional token argument." >&2
  exit 2
fi

token=""
token_source=""

if [[ "$sops_requested" -eq 1 ]]; then
  build_sops_extract "$sops_key" >/dev/null
  token=$(extract_from_sops "$sops_file" "$sops_key")
  token_source="sops:${sops_file} (${sops_key})"
elif [[ "$positional_set" -eq 1 ]]; then
  echo "Warning: Passing a token as a CLI argument exposes it to shell history and 'ps'. Prefer -k/--key, stdin, or GH_TOKEN." >&2
  token="$positional_token"
  token_source="cli-arg"
else
  if [[ ! -t 0 ]]; then
    IFS= read -r stdin_token || true
    stdin_token="${stdin_token%$'\r'}"
    if [[ -n "$stdin_token" ]]; then
      token="$stdin_token"
      token_source="stdin"
    fi
    unset stdin_token
  fi

  if [[ -z "${token:-}" ]]; then
    if [[ -n "${GH_TOKEN:-}" ]]; then
      token="$GH_TOKEN"
      token_source="env:GH_TOKEN"
    elif [[ -n "${GITHUB_TOKEN:-}" ]]; then
      token="$GITHUB_TOKEN"
      token_source="env:GITHUB_TOKEN"
    elif [[ -f "$sops_file" ]]; then
      token=$(extract_from_sops "$sops_file" "$sops_key")
      token_source="sops:${sops_file} (${sops_key})"
    else
      show_help >&2
      exit 2
    fi
  fi
fi

if [[ -z "${token:-}" ]]; then
  echo "Error: Resolved token from '${token_source}' is empty." >&2
  exit 2
fi

if [[ "$token" == *$'\n'* || "$token" == *$'\r'* || "$token" == *'"'* ]]; then
  echo "Error: Token contains invalid control or quote characters." >&2
  unset token
  exit 2
fi

umask 077
tmp_dir=$(mktemp -d -t gh-check-token-XXXXXX)
hdr="$tmp_dir/headers.txt"
body="$tmp_dir/body.json"
trap 'rm -rf "${tmp_dir:-}"; unset token positional_token' EXIT INT TERM

# Pass Authorization header via process substitution to hide the token from ps
http_code=""
curl_rc=0
http_code=$(curl -sS --connect-timeout 5 --max-time 15 -D "$hdr" -o "$body" -w "%{http_code}" \
  -K <(printf 'header = "Authorization: Bearer %s"\n' "$token") \
  -H "Accept: application/vnd.github+json" \
  -H "X-GitHub-Api-Version: 2022-11-28" \
  "$API_URL") || curl_rc=$?

unset token positional_token

if [[ "$curl_rc" -ne 0 ]]; then
  echo "Error: GitHub API request failed (curl exit code: $curl_rc)." >&2
  exit 1
fi

echo "Source: $token_source"
grep -iE "^(HTTP/|x-oauth-scopes:|x-accepted-oauth-scopes:|github-authentication-token-expiration:|x-ratelimit-)" "$hdr" || true

echo "--- BODY ---"
jq '{login, type, message, status}' "$body" 2>/dev/null || cat "$body"

[[ "$http_code" == "200" ]]
