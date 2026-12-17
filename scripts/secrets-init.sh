#!/usr/bin/env bash
# Usage: scripts/secrets-init.sh [--bundle PATH] [--identity PATH] [--force]
# Generate a recovery age identity and a passphrase-encrypted bootstrap copy.
set -euo pipefail

bundle="$HOME/Downloads/recovery.age"
identity="${SOPS_AGE_KEY_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt}"
force=0

while (($#)); do
  case "$1" in
    --bundle)
      bundle=${2:-}
      [[ -n $bundle ]] || {
        echo "secrets-init: --bundle needs a path" >&2
        exit 2
      }
      shift
      ;;
    --identity)
      identity=${2:-}
      [[ -n $identity ]] || {
        echo "secrets-init: --identity needs a path" >&2
        exit 2
      }
      shift
      ;;
    --force) force=1 ;;
    -h | --help)
      sed -n '2,3p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "unknown option: $1" >&2
      exit 2
      ;;
  esac
  shift
done

if [[ -e $bundle || -e $identity ]] && ((!force)); then
  echo "secrets-init: refusing to overwrite existing bootstrap material" >&2
  echo "  bundle:   $bundle" >&2
  echo "  identity: $identity" >&2
  echo "rerun with --force after confirming the old recovery key is backed up" >&2
  exit 1
fi

if command -v age >/dev/null 2>&1; then
  age_cmd=(age)
else
  command -v nix >/dev/null 2>&1 || {
    echo "secrets-init: age is missing and nix is not available" >&2
    exit 1
  }
  age_cmd=(nix shell nixpkgs#age -c age)
fi

if command -v age-keygen >/dev/null 2>&1; then
  age_keygen_cmd=(age-keygen)
else
  age_keygen_cmd=(nix shell nixpkgs#age -c age-keygen)
fi

umask 077
mkdir -p "$(dirname "$bundle")" "$(dirname "$identity")"

workdir=$(mktemp -d "${TMPDIR:-/tmp}/nix-config-recovery.XXXXXX")
plaintext="$workdir/keys.txt"
encrypted_tmp=$(mktemp "$(dirname "$bundle")/.recovery.age.XXXXXX")
cleanup() {
  rm -rf -- "$workdir"
  rm -f -- "$encrypted_tmp"
}
trap cleanup EXIT

rm -f -- "$encrypted_tmp"
"${age_keygen_cmd[@]}" -o "$plaintext"
chmod 600 "$plaintext"

public_key=$("${age_keygen_cmd[@]}" -y "$plaintext")

echo "Recovery public key:"
echo "  $public_key"
echo
echo "Enter a high-entropy passphrase stored in 1Password."
echo "This passphrase must remain usable without access to this machine."
"${age_cmd[@]}" --passphrase -o "$encrypted_tmp" "$plaintext"

chmod 600 "$encrypted_tmp"
mv -- "$encrypted_tmp" "$bundle"
install -m 600 "$plaintext" "$identity"

echo
echo "Created:"
echo "  encrypted recovery identity: $bundle"
echo "  local operator identity:     $identity"
echo
echo "Next:"
echo "  1. Upload $bundle to 1Password as a Document."
echo "  2. Store the local operator identity in a 1Password item field."
echo "     Suggested item: SOPS Age Identity"
echo "     Suggested field: private key"
echo "     Alternatively upload keys.txt as a 1Password Document."
echo "  3. Store the passphrase in a separate 1Password item or offline backup."
echo "  4. Do not add the recovery bundle to git."
echo "  5. Add the recovery public key to the SOPS recipient policy."
