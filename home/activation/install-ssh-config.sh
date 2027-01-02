#!/usr/bin/env bash
set -euo pipefail

src="${1:?source SSH config path required}"
dst_dir="${HOME:?HOME must be set}/.ssh"
dst="$dst_dir/config"

install -d -m 700 "$dst_dir"

tmp=""
cleanup() {
  if [ -n "$tmp" ]; then
    rm -f "$tmp"
  fi
}
trap cleanup EXIT

# Why: stage to a sibling temp file and atomically replace via mv -Tf so
# ~/.ssh/config is never missing or truncated mid-write, and a directory
# target fails closed with temp cleanup.
tmp="$(mktemp "$dst_dir/.config.XXXXXX")"
install -T -m 600 "$src" "$tmp"
mv -Tf "$tmp" "$dst"
tmp=""
