#!/usr/bin/env bash
set -euo pipefail

: "${TMUX_CONF:?TMUX_CONF must be set}"
: "${TMPDIR:?TMPDIR must be set}"

echo "🪟 [Tmux] Checking home/config/tmux.conf..."

# Why: isolate scratch state and remove it on exit to avoid shared $TMPDIR leaks, collisions, and stale-state false passes.
work_dir=$(mktemp -d "${TMPDIR%/}/tmux-check.XXXXXX")
sock="$work_dir/tmux-check.sock"
clip_file="$work_dir/clip"
cleanup() {
  tmux -S "$sock" kill-server 2>/dev/null || true
  rm -rf "$work_dir"
}
trap cleanup EXIT

tmux -S "$sock" -f /dev/null new-session -d -s check
tmux -S "$sock" source-file "$TMUX_CONF"

root_keys=$(tmux -S "$sock" list-keys -T root)
for k in "M-Left" "M-Down" "M-Up" "M-Right" "M-S-Left" "M-S-Right"; do
  grep -Fq "$k" <<<"$root_keys"
done

# Why: capture output before grep -Eq to avoid latent SIGPIPE (141) under pipefail.
copy_keys=$(tmux -S "$sock" list-keys -T copy-mode-vi)
grep -Eq 'copy-mode-vi +y +send-keys -X copy-pipe-and-cancel$' <<<"$copy_keys"
[ "$(tmux -S "$sock" show-options -sv set-clipboard)" = "on" ]

env_vars=$(tmux -S "$sock" show-options -gv update-environment)
for v in WAYLAND_DISPLAY XDG_RUNTIME_DIR NIRI_SOCKET; do
  grep -Fxq "$v" <<<"$env_vars"
done

copy_cmd=$(tmux -S "$sock" show-options -sv copy-command)
sh -n -c "$copy_cmd"

mkdir -p "$work_dir/bin"
cat >"$work_dir/bin/wl-copy" <<'EOF'
#!/bin/sh
cat > "$CLIP_FILE"
EOF
chmod +x "$work_dir/bin/wl-copy"

env -u SSH_CONNECTION CLIP_FILE="$clip_file" PATH="$work_dir/bin:$PATH" WAYLAND_DISPLAY="wayland-1" sh -c "$copy_cmd" <<<"local-clip"
[ "$(cat "$clip_file")" = "local-clip" ]
rm -f "$clip_file"

CLIP_FILE="$clip_file" PATH="$work_dir/bin:$PATH" WAYLAND_DISPLAY="wayland-1" SSH_CONNECTION="1.2.3.4 1234 5.6.7.8 22" sh -c "$copy_cmd" <<<"ssh-clip"
[ ! -e "$clip_file" ]

env -u WAYLAND_DISPLAY -u SSH_CONNECTION CLIP_FILE="$clip_file" PATH="$work_dir/bin:$PATH" sh -c "$copy_cmd" <<<"headless-clip"
[ ! -e "$clip_file" ]

echo "✅ [Tmux] tmux.conf parsed and passed binding & clipboard guard checks!"
