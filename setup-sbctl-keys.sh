#!/usr/bin/env bash
# Create and verify the local sbctl Secure Boot key bundle.
#
# Usage:
#   ./setup-sbctl-keys.sh
#   ./setup-sbctl-keys.sh --backup /path/to/sbctl-backup.tar.gz.age
#   ./setup-sbctl-keys.sh --no-backup
#   ./setup-sbctl-keys.sh <host>
#
# The script invokes sudo itself. It never enrolls keys in firmware.
set -euo pipefail
umask 077

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
host=""
backup_path=""
do_backup=1

usage() {
  cat <<'EOF'
Usage: setup-sbctl-keys.sh [host] [--backup PATH] [--no-backup]

Build sbctl from this flake, create the local Secure Boot keys if needed,
verify the key files and print sbctl status. By default it also creates an
age-encrypted backup and verifies that the backup can be decrypted.

The script calls sudo itself; run it as your normal user.
EOF
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

while (($#)); do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --no-backup)
      do_backup=0
      ;;
    --backup)
      (($# >= 2)) || die "--backup needs a path"
      backup_path=$2
      shift
      ;;
    --backup=*)
      backup_path=${1#*=}
      ;;
    -*)
      die "unknown option: $1"
      ;;
    *)
      [[ -z $host ]] || die "only one host may be named"
      host=$1
      ;;
  esac
  shift
done

[[ $(uname -s) == Linux ]] || die "run this on the NixOS target"
((EUID != 0)) || die "run this as your normal user; the script calls sudo"

for command in nix sudo tar find sort; do
  command -v "$command" >/dev/null || die "missing command: $command"
done

if [[ -z $host ]]; then
  host=$(hostname -s 2>/dev/null || uname -n)
fi
[[ -d $repo/hosts/nixos/$host ]] ||
  die "no NixOS profile for '$host' under $repo/hosts/nixos"

cd "$repo"

echo "==> building sbctl for $host"
sbctl_store=$(
  nix build --no-link --print-out-paths \
    ".#nixosConfigurations.$host.pkgs.sbctl" | tail -n 1
)
sbctl=$sbctl_store/bin/sbctl
[[ -x $sbctl ]] || die "sbctl was not built at $sbctl"

age_bin=""
if ((do_backup)); then
  age_bin=$(command -v age || true)
  if [[ -z $age_bin ]]; then
    echo "==> age is not installed; building it from the flake"
    age_store=$(
      nix build --no-link --print-out-paths \
        ".#nixosConfigurations.$host.pkgs.age" | tail -n 1
    )
    age_bin=$age_store/bin/age
  fi
  [[ -x $age_bin ]] || die "age was not built at $age_bin"
fi

pki_dir=/var/lib/sbctl
keys_dir=$pki_dir/keys

if ((do_backup)); then
  if [[ -z $backup_path ]]; then
    backup_path=$HOME/sbctl-backup-$(date +%Y%m%d-%H%M%S).tar.gz.age
  fi
  backup_dir=$(dirname -- "$backup_path")
  [[ -d $backup_dir ]] || die "backup directory does not exist: $backup_dir"
  [[ -w $backup_dir ]] || die "backup directory is not writable: $backup_dir"
  [[ ! -e $backup_path ]] || die "backup path already exists: $backup_path"
else
  echo "warning: --no-backup selected; the generated private keys will be unbacked" >&2
fi

echo "==> authenticating with sudo"
sudo -v

echo "==> sbctl status before key creation"
status_before=$(sudo "$sbctl" status)
printf '%s\n' "$status_before"

if grep -q 'Secure Boot:.*Enabled' <<<"$status_before"; then
  die "Secure Boot is already enabled; do not replace the local keys in this state"
fi
if ! grep -q 'Setup Mode:.*Enabled' <<<"$status_before"; then
  echo "warning: Setup Mode is not reported as Enabled; enrollment will have to wait" >&2
fi

present=0
for key in PK KEK db; do
  if sudo test -d "$keys_dir/$key"; then
    present=$((present + 1))
  fi
done

case "$present" in
  3)
    echo "==> existing sbctl keys found; refusing to regenerate them"
    ;;
  0)
    echo "==> creating sbctl keys"
    sudo "$sbctl" create-keys
    ;;
  *)
    die "partial sbctl key set found in $keys_dir; inspect and back it up before changing it"
    ;;
esac

echo "==> enforcing root-only private key permissions"
sudo find "$keys_dir" -type f -name '*.key' -exec chown root:root {} +
sudo find "$keys_dir" -type f -name '*.key' -exec chmod 400 {} +

mapfile -d '' key_files < <(
  sudo find "$keys_dir" -type f -name '*.key' -print0
)
((${#key_files[@]} >= 3)) ||
  die "expected at least three private key files under $keys_dir"

bad_permissions=$(
  sudo find "$keys_dir" -type f -name '*.key' \
    \( ! -user root -o ! -group root -o -perm /077 \) -print
)
[[ -z $bad_permissions ]] ||
  {
    printf 'error: private key permissions are not root-only:\n%s\n' \
      "$bad_permissions" >&2
    exit 1
  }

sudo test -s "$pki_dir/GUID" ||
  die "missing or empty owner GUID: $pki_dir/GUID"

echo "==> key files"
sudo find "$pki_dir" -maxdepth 3 -type f \
  -printf '%M %u:%g %8s %p\n' | sort

echo "==> owner GUID"
sudo cat "$pki_dir/GUID"

echo "==> sbctl status after key creation"
sudo "$sbctl" status

if ((do_backup)); then
  tmp_backup="${backup_path}.tmp.$$"
  cleanup() {
    rm -f -- "$tmp_backup"
  }
  trap cleanup EXIT

  echo "==> creating encrypted backup: $backup_path"
  sudo tar -C /var/lib -czf - sbctl |
    "$age_bin" -p -o "$tmp_backup"

  echo "==> verifying encrypted backup"
  "$age_bin" -d "$tmp_backup" |
    tar -tzf - >/dev/null

  chmod 600 "$tmp_backup"
  mv -- "$tmp_backup" "$backup_path"
  trap - EXIT

  echo "==> backup OK"
  sha256sum "$backup_path"
fi

cat <<EOF

sbctl keys are ready.
Next: run scripts/switch.sh, reboot, and verify the signed boot chain with
sudo sbctl verify. Do not run sbctl enroll-keys yet.
EOF
