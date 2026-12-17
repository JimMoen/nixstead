#!/usr/bin/env bash
# Run SOPS with the repository's operator age identity.
set -euo pipefail

identity="${SOPS_AGE_KEY_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt}"
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

if [[ ! -f $identity ]]; then
  echo "secrets: missing age identity at $identity" >&2
  echo "run scripts/secrets-bootstrap.sh first" >&2
  exit 1
fi

export SOPS_AGE_KEY_FILE="$identity"
export SOPS_EDITOR="$repo/scripts/sops-editor.sh"

if command -v sops >/dev/null 2>&1; then
  exec sops "$@"
fi

command -v nix >/dev/null 2>&1 || {
  echo "secrets: sops is missing and nix is not available" >&2
  exit 1
}

exec nix shell nixpkgs#sops -c sops "$@"
