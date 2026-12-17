#!/usr/bin/env bash
# Usage: scripts/op-age-key.sh [--ref REF | --document TITLE] [--vault VAULT] [--identity PATH] [--force]
# Fetch the SOPS age identity from a 1Password item field, attachment, or Document.
set -euo pipefail

ref="${SOPS_AGE_KEY_OP_REF:-op://Private/SOPS Age Identity/private key}"
document=""
vault="Private"
identity="${SOPS_AGE_KEY_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt}"
force=0

while (($#)); do
  case "$1" in
    --ref)
      ref=${2:-}
      [[ -n $ref ]] || {
        echo "op-age-key: --ref needs a secret reference" >&2
        exit 2
      }
      shift
      ;;
    --document)
      document=${2:-}
      [[ -n $document ]] || {
        echo "op-age-key: --document needs a title" >&2
        exit 2
      }
      shift
      ;;
    --vault)
      vault=${2:-}
      [[ -n $vault ]] || {
        echo "op-age-key: --vault needs a name" >&2
        exit 2
      }
      shift
      ;;
    --identity)
      identity=${2:-}
      [[ -n $identity ]] || {
        echo "op-age-key: --identity needs a path" >&2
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

command -v op >/dev/null 2>&1 || {
  echo "op-age-key: 1Password CLI is not on PATH" >&2
  exit 1
}

if [[ -e $identity ]] && ((!force)); then
  echo "op-age-key: identity already exists at $identity"
  exit 0
fi

umask 077
identity_dir=$(dirname "$identity")
mkdir -p "$identity_dir"
[[ $identity_dir == . ]] || chmod 700 "$identity_dir"

workdir=$(mktemp -d "$identity_dir/.op-age-key.XXXXXX")
plaintext_tmp="$workdir/keys.txt"
cleanup() {
  rm -rf -- "$workdir"
}
trap cleanup EXIT

if [[ -n $document ]]; then
  op document get "$document" --vault "$vault" --out-file "$plaintext_tmp" --file-mode 0600
else
  op read --out-file "$plaintext_tmp" --file-mode 0600 "$ref"
fi
chmod 600 "$plaintext_tmp"

if command -v age-keygen >/dev/null 2>&1; then
  age_keygen_cmd=(age-keygen)
else
  command -v nix >/dev/null 2>&1 || {
    echo "op-age-key: age-keygen is missing and nix is not available" >&2
    exit 1
  }
  age_keygen_cmd=(nix shell nixpkgs#age -c age-keygen)
fi

"${age_keygen_cmd[@]}" -y "$plaintext_tmp" >/dev/null
mv -- "$plaintext_tmp" "$identity"

echo "Fetched SOPS age identity from 1Password to $identity"
