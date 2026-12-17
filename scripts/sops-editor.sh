#!/usr/bin/env bash
# Open a decrypted SOPS document without exposing it to editor extensions or
# local history.
set -euo pipefail

if (($# != 1)); then
  echo "usage: sops-editor.sh <file>" >&2
  exit 2
fi

file=$1

clear_clipboard() {
  if command -v pbcopy >/dev/null 2>&1; then
    pbcopy </dev/null || true
  fi
}

if [[ -n ${NIXSTEAD_SECRET_EDITOR:-} ]]; then
  trap clear_clipboard EXIT
  "${NIXSTEAD_SECRET_EDITOR}" "$file"
  exit 0
fi

if ! command -v code >/dev/null 2>&1; then
  trap clear_clipboard EXIT
  "${EDITOR:-vi}" "$file"
  exit 0
fi

profile_dir=$(mktemp -d "${TMPDIR:-/tmp}/nixstead-sops-profile.XXXXXX")
cleanup() {
  clear_clipboard
  rm -rf "$profile_dir"
}
trap cleanup EXIT

mkdir -p "$profile_dir/User"
cat >"$profile_dir/User/settings.json" <<'JSON'
{
  "workbench.localHistory.enabled": false,
  "telemetry.telemetryLevel": "off",
  "editor.inlineSuggest.enabled": false,
  "chat.disableAIFeatures": true
}
JSON

VSCODE_TELEMETRY_OPTOUT=1 code --wait --disable-extensions --user-data-dir "$profile_dir" "$file"
