#!/usr/bin/env bash
set -euo pipefail

: "${LAPTOP_SSH_ACTIVATION:?LAPTOP_SSH_ACTIVATION must be set}"
: "${DESKTOP_SSH_ACTIVATION:?DESKTOP_SSH_ACTIVATION must be set}"
: "${TMPDIR:?TMPDIR must be set}"

work_dir="$(mktemp -d "${TMPDIR%/}/host-contracts.XXXXXX")"
trap 'rm -rf "$work_dir"' EXIT

ro_old="$work_dir/ro-old"
printf 'old\n' >"$ro_old"
chmod 444 "$ro_old"

run_activation() {
  local home_dir="$1"
  local script_file="$2"
  local mode="${3:-}"
  (
    export HOME="$home_dir"
    if [[ "$mode" == "dry" ]]; then
      export DRY_RUN=1
    else
      unset DRY_RUN
    fi
    # shellcheck disable=SC2329
    run() {
      if [[ "${DRY_RUN:-}" == "1" ]]; then
        echo "$*"
      else
        "$@"
      fi
    }
    # shellcheck disable=SC1090
    source "$script_file"
  )
}

assert_no_temp_files() {
  local ssh_dir="$1"
  local label="$2"
  local leftovers
  leftovers="$(find "$ssh_dir" -mindepth 1 -maxdepth 1 ! -name 'config' -print)"
  if [[ -n "$leftovers" ]]; then
    echo "ERROR: [$label] leftover temp files found: $leftovers" >&2
    exit 1
  fi
}

assert_materialized_ssh() {
  local home_dir="$1"
  local label="$2"
  local ssh_dir="$home_dir/.ssh"
  local ssh_cfg="$ssh_dir/config"
  local dir_mode cfg_mode

  if [[ ! -d "$ssh_dir" || -L "$ssh_dir" ]]; then
    echo "ERROR: [$label] $ssh_dir must be a real directory" >&2
    exit 1
  fi
  dir_mode="$(stat -c '%a' "$ssh_dir")"
  if [[ "$dir_mode" != "700" ]]; then
    echo "ERROR: [$label] expected $ssh_dir mode 700, got $dir_mode" >&2
    exit 1
  fi

  if [[ ! -f "$ssh_cfg" || -L "$ssh_cfg" ]]; then
    echo "ERROR: [$label] $ssh_cfg must be a regular non-symlink file" >&2
    exit 1
  fi
  cfg_mode="$(stat -c '%a' "$ssh_cfg")"
  if [[ "$cfg_mode" != "600" ]]; then
    echo "ERROR: [$label] expected $ssh_cfg mode 600, got $cfg_mode" >&2
    exit 1
  fi

  assert_no_temp_files "$ssh_dir" "$label"
}

verify_host_activation() {
  local host="$1"
  local script_file="$2"

  # 1. Fresh $HOME
  local home_fresh="$work_dir/${host}-fresh"
  mkdir -p "$home_fresh"
  run_activation "$home_fresh" "$script_file"
  assert_materialized_ssh "$home_fresh" "$host/fresh"

  # 2. Pre-existing 0755 .ssh + read-only symlink .ssh/config -> $ro_old
  local home_upgrade="$work_dir/${host}-upgrade"
  mkdir -p "$home_upgrade/.ssh"
  chmod 755 "$home_upgrade/.ssh"
  ln -s "$ro_old" "$home_upgrade/.ssh/config"
  run_activation "$home_upgrade" "$script_file"
  assert_materialized_ssh "$home_upgrade" "$host/upgrade"
  if ! cmp -s "$home_fresh/.ssh/config" "$home_upgrade/.ssh/config"; then
    echo "ERROR: [$host/upgrade] materialized config differs from fresh run" >&2
    exit 1
  fi

  # 3. Pre-existing regular 0644 .ssh/config with stale content
  local home_regular="$work_dir/${host}-regular"
  mkdir -p "$home_regular/.ssh"
  chmod 700 "$home_regular/.ssh"
  printf 'Host stale\n  HostName 127.0.0.1\n' >"$home_regular/.ssh/config"
  chmod 644 "$home_regular/.ssh/config"
  run_activation "$home_regular" "$script_file"
  assert_materialized_ssh "$home_regular" "$host/regular"
  if ! cmp -s "$home_fresh/.ssh/config" "$home_regular/.ssh/config"; then
    echo "ERROR: [$host/regular] materialized config differs from fresh run" >&2
    exit 1
  fi

  # 4. Pre-existing directory at $HOME/.ssh/config must fail closed with no leftovers
  local home_dir_target="$work_dir/${host}-dir-target"
  mkdir -p "$home_dir_target/.ssh/config"
  if run_activation "$home_dir_target" "$script_file" >/dev/null 2>&1; then
    echo "ERROR: [$host/dir-target] expected activation to fail when .ssh/config is a directory" >&2
    exit 1
  fi
  if [[ ! -d "$home_dir_target/.ssh/config" || -L "$home_dir_target/.ssh/config" ]]; then
    echo "ERROR: [$host/dir-target] pre-existing .ssh/config directory must remain intact" >&2
    exit 1
  fi
  assert_no_temp_files "$home_dir_target/.ssh" "$host/dir-target"

  # 5. DRY_RUN=1 on empty $HOME must print planned command and create nothing
  local home_dry="$work_dir/${host}-dry"
  mkdir -p "$home_dry"
  local dry_out
  dry_out="$(run_activation "$home_dry" "$script_file" dry)"
  if [[ -z "$dry_out" ]]; then
    echo "ERROR: [$host/dry] expected non-empty stdout under DRY_RUN=1" >&2
    exit 1
  fi
  if [[ -e "$home_dry/.ssh" ]]; then
    echo "ERROR: [$host/dry] DRY_RUN=1 must not create $home_dry/.ssh" >&2
    exit 1
  fi
}

echo "🖥️ [Host Contracts] Verifying laptop & desktop SSH activation scripts..."
verify_host_activation laptop "$LAPTOP_SSH_ACTIVATION"
verify_host_activation desktop "$DESKTOP_SSH_ACTIVATION"

echo "🖥️ [Host Contracts] Verifying laptop vs desktop SSH scoping..."
laptop_ssh_cfg="$work_dir/laptop-fresh/.ssh/config"
desktop_ssh_cfg="$work_dir/desktop-fresh/.ssh/config"

laptop_only_host="Host server-remote"
grep -Fq "$laptop_only_host" "$laptop_ssh_cfg"
if grep -Fq "$laptop_only_host" "$desktop_ssh_cfg"; then
  echo "ERROR: '$laptop_only_host' leaked into desktop .ssh/config" >&2
  exit 1
fi

for h in "Host laptop" "Host desktop" "Host webos-tv" "Host phone" "Host tablet" "Host *"; do
  grep -Fq "$h" "$laptop_ssh_cfg"
  grep -Fq "$h" "$desktop_ssh_cfg"
done

echo "✅ [Host Contracts] All host-specialization contracts passed!"
