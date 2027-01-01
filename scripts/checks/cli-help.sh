#!/usr/bin/env bash
set -euo pipefail

: "${CLI_BIN:?CLI_BIN must be set}"
: "${TMPDIR:?TMPDIR must be set}"

if [ "$#" -eq 0 ]; then
  echo "ERROR: at least one CLI command name must be passed as an argument" >&2
  exit 1
fi

echo "📖 [CLI Help] Verifying -h / --help contracts for custom wrappers..."

for cmd in "$@"; do
  bin="$CLI_BIN/bin/$cmd"
  [ -x "$bin" ] || {
    echo "Missing executable: $bin" >&2
    exit 1
  }
  for flag in -h --help; do
    help_out=$(HOME="$TMPDIR" XDG_CACHE_HOME="$TMPDIR/cache" XDG_VIDEOS_DIR="$TMPDIR/videos" "$bin" "$flag")
    if ! grep -iFq "usage: $cmd" <<<"$help_out"; then
      echo "ERROR: '$cmd $flag' missing 'Usage: $cmd' in stdout" >&2
      printf '%s\n' "$help_out" >&2
      exit 1
    fi
    if grep -Fq "/nix/store/" <<<"$help_out"; then
      echo "ERROR: '$cmd $flag' leaked /nix/store/ path in stdout" >&2
      printf '%s\n' "$help_out" >&2
      exit 1
    fi
  done
  # Why: gate subcommand checks on the "$@" seam so callers can test subsets and reuse [ -x "$bin" ].
  if [ "$cmd" = "paperctl" ]; then
    for sub in scan print status; do
      for flag in -h --help; do
        help_out=$(HOME="$TMPDIR" XDG_CACHE_HOME="$TMPDIR/cache" "$bin" "$sub" "$flag")
        if ! grep -Fq "Usage: paperctl $sub" <<<"$help_out"; then
          echo "ERROR: 'paperctl $sub $flag' missing 'Usage: paperctl $sub' in stdout" >&2
          printf '%s\n' "$help_out" >&2
          exit 1
        fi
        if grep -Fq "/nix/store/" <<<"$help_out"; then
          echo "ERROR: 'paperctl $sub $flag' leaked /nix/store/ path in stdout" >&2
          printf '%s\n' "$help_out" >&2
          exit 1
        fi
      done
    done
  fi
done

echo "✅ [CLI Help] All custom CLI wrappers passed -h / --help checks!"
