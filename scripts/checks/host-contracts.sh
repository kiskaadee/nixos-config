#!/usr/bin/env bash
set -euo pipefail

: "${LAPTOP_SSH_FILE:?LAPTOP_SSH_FILE must be set}"
: "${DESKTOP_SSH_FILE:?DESKTOP_SSH_FILE must be set}"

echo "🖥️ [Host Contracts] Verifying laptop vs desktop SSH scoping..."

laptop_only_host="Host server-remote"
grep -Fq "$laptop_only_host" "$LAPTOP_SSH_FILE"
if grep -Fq "$laptop_only_host" "$DESKTOP_SSH_FILE"; then
  echo "ERROR: '$laptop_only_host' leaked into desktop .ssh/config" >&2
  exit 1
fi

for h in "Host laptop" "Host desktop" "Host webos-tv" "Host phone" "Host tablet" "Host *"; do
  grep -Fq "$h" "$LAPTOP_SSH_FILE"
  grep -Fq "$h" "$DESKTOP_SSH_FILE"
done

echo "✅ [Host Contracts] All host-specialization contracts passed!"
