#!/usr/bin/env bash
# Check local prerequisites for SOPS, SSH agent forwarding, and repo hygiene.
set -uo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
identity="${SOPS_AGE_KEY_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt}"
bundle="${RECOVERY_BUNDLE:-}"
failures=0
warnings=0

ok() {
  printf 'ok: %s\n' "$*"
}

warn() {
  printf 'warn: %s\n' "$*" >&2
  ((warnings += 1))
}

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  ((failures += 1))
}

check_command() {
  local command_name=$1
  if command -v "$command_name" >/dev/null 2>&1; then
    ok "$command_name is on PATH"
  else
    warn "$command_name is not on PATH"
  fi
}

check_command age
check_command age-keygen
check_command gitleaks
check_command op
check_command sops
check_command ssh-to-age

if [[ -n $bundle && -f $bundle ]]; then
  ok "external recovery bundle exists: $bundle"
elif [[ -n $bundle ]]; then
  fail "external recovery bundle is missing: $bundle"
else
  warn "external recovery bundle is not set; keep it in 1Password"
fi

if [[ -f $identity ]]; then
  mode=$(stat -f '%Lp' "$identity" 2>/dev/null || stat -c '%a' "$identity" 2>/dev/null || true)
  case "$mode" in
    600 | 400) ok "operator age identity has private mode $mode" ;;
    *) fail "operator age identity has unsafe mode ${mode:-unknown}: $identity" ;;
  esac
  if command -v age-keygen >/dev/null 2>&1; then
    age-keygen -y "$identity" >/dev/null 2>&1 || fail "operator age identity is invalid"
  fi
else
  warn "operator age identity is missing: $identity"
fi

if command -v sops >/dev/null 2>&1 && [[ -f $identity ]]; then
  shopt -s nullglob
  files=("$repo"/secrets/data/*.sops.*)
  if ((${#files[@]} == 0)); then
    warn "no encrypted SOPS documents exist yet"
  else
    for file in "${files[@]}"; do
      if SOPS_AGE_KEY_FILE="$identity" sops --decrypt "$file" >/dev/null 2>&1; then
        ok "SOPS document decrypts: ${file#"$repo"/}"
      else
        fail "SOPS document cannot be decrypted: ${file#"$repo"/}"
      fi
    done
  fi
fi

tracked_plaintext=$(git -C "$repo" ls-files \
  'secrets/**/*.plain' \
  'secrets/**/*.decrypted' \
  'secrets/bootstrap/*.key' \
  'recovery.age' \
  'secrets/**/recovery.age')
if [[ -n $tracked_plaintext ]]; then
  fail "plaintext or recovery secret paths are tracked:"
  printf '%s\n' "$tracked_plaintext" >&2
else
  ok "no known plaintext secret paths are tracked"
fi

if [[ -n ${SSH_AUTH_SOCK:-} && -S ${SSH_AUTH_SOCK:-} ]]; then
  if command -v ssh-add >/dev/null 2>&1 && ssh-add -L >/dev/null 2>&1; then
    ok "SSH agent is reachable at $SSH_AUTH_SOCK"
  else
    warn "SSH_AUTH_SOCK is set but ssh-add cannot list identities"
  fi
else
  warn "SSH_AUTH_SOCK is unset; agent forwarding is not active in this shell"
fi

if [[ $(uname -s) == Darwin ]]; then
  one_password_socket="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
  if [[ -S $one_password_socket ]]; then
    ok "1Password SSH agent socket exists"
  else
    warn "1Password SSH agent socket is missing: $one_password_socket"
  fi
fi

runtime_view="$HOME/.config/nixstead"
if [[ -L $runtime_view ]]; then
  if [[ $(cd "$runtime_view" 2>/dev/null && pwd -P) == $(cd "$repo" && pwd -P) ]]; then
    ok "runtime repo view resolves to this checkout: $runtime_view"
  else
    warn "runtime repo view points elsewhere: $runtime_view"
  fi
else
  warn "runtime repo view is missing: $runtime_view"
fi

if [[ -n $(git -C "$repo" status --short) ]]; then
  warn "working tree has uncommitted changes"
fi

if ((failures > 0)); then
  printf '\n%d failure(s), %d warning(s)\n' "$failures" "$warnings" >&2
  exit 1
fi

printf '\n0 failures, %d warning(s)\n' "$warnings"
