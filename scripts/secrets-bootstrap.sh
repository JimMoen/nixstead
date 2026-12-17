#!/usr/bin/env bash
# Usage: scripts/secrets-bootstrap.sh --bundle PATH [--identity PATH] [--force]
# Decrypt the recovery age identity before the first secret-dependent switch.
set -euo pipefail

bundle=""
identity="${SOPS_AGE_KEY_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt}"
force=0

while (($#)); do
  case "$1" in
    --bundle)
      bundle=${2:-}
      [[ -n $bundle ]] || {
        echo "secrets-bootstrap: --bundle needs a path" >&2
        exit 2
      }
      shift
      ;;
    --identity)
      identity=${2:-}
      [[ -n $identity ]] || {
        echo "secrets-bootstrap: --identity needs a path" >&2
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

if [[ -z $bundle ]]; then
  echo "secrets-bootstrap: --bundle is required" >&2
  echo "download recovery.age from 1Password and pass its path" >&2
  exit 2
fi

if [[ ! -f $bundle ]]; then
  echo "secrets-bootstrap: missing $bundle" >&2
  echo "download it from 1Password on this machine" >&2
  exit 1
fi

if [[ -e $identity ]] && ((!force)); then
  echo "secrets-bootstrap: identity already exists at $identity"
  exit 0
fi

if command -v age >/dev/null 2>&1; then
  age_cmd=(age)
else
  command -v nix >/dev/null 2>&1 || {
    echo "secrets-bootstrap: age is missing and nix is not available" >&2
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
identity_dir=$(dirname "$identity")
mkdir -p "$identity_dir"
[[ $identity_dir == . ]] || chmod 700 "$identity_dir"

workdir=$(mktemp -d "$identity_dir/.sops-bootstrap.XXXXXX")
plaintext_tmp="$workdir/keys.txt"
cleanup() {
  rm -rf -- "$workdir"
}
trap cleanup EXIT

"${age_cmd[@]}" --decrypt -o "$plaintext_tmp" "$bundle"
chmod 600 "$plaintext_tmp"
"${age_keygen_cmd[@]}" -y "$plaintext_tmp" >/dev/null
mv -- "$plaintext_tmp" "$identity"

echo "Decrypted recovery identity to $identity"
