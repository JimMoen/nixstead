#!/usr/bin/env bash
# Bring a fresh Mac from "nothing installed" to "this configuration applied".
#
#   scripts/bootstrap.sh --dry-run      # say what it would do, change nothing
#   scripts/bootstrap.sh                # install what is missing, then switch
#   scripts/bootstrap.sh --host deck      # use a device profile other than this
#                                       # machine's own hostname
#   scripts/bootstrap.sh --recovery-bundle ~/Downloads/recovery.age
#                                       # decrypt a bundle downloaded from 1Password
#   scripts/bootstrap.sh --age-key-ref 'op://Private/SOPS Age Identity/private key'
#                                       # fetch the age identity through 1Password CLI
#   scripts/bootstrap.sh --age-key-document 'SOPS Age Identity'
#                                       # fetch the age identity from a 1Password Document
#
# This is the machine-level half of a migration: Nix itself and the first
# activation. Steps that require manual approval are printed at the end.
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
dry=0
host=""
recovery_bundle=""
age_key_ref="${SOPS_AGE_KEY_OP_REF:-op://Private/SOPS Age Identity/private key}"
age_key_document=""
age_key_vault="Private"

while (($#)); do
  case "$1" in
    -n | --dry-run) dry=1 ;;
    --host)
      host=${2:-}
      [[ -n $host ]] || {
        echo "bootstrap: --host needs a name" >&2
        exit 2
      }
      shift
      ;;
    --recovery-bundle)
      recovery_bundle=${2:-}
      [[ -n $recovery_bundle ]] || {
        echo "bootstrap: --recovery-bundle needs a path" >&2
        exit 2
      }
      shift
      ;;
    --age-key-ref)
      age_key_ref=${2:-}
      [[ -n $age_key_ref ]] || {
        echo "bootstrap: --age-key-ref needs a secret reference" >&2
        exit 2
      }
      shift
      ;;
    --age-key-document)
      age_key_document=${2:-}
      [[ -n $age_key_document ]] || {
        echo "bootstrap: --age-key-document needs a title" >&2
        exit 2
      }
      shift
      ;;
    --age-key-vault)
      age_key_vault=${2:-}
      [[ -n $age_key_vault ]] || {
        echo "bootstrap: --age-key-vault needs a name" >&2
        exit 2
      }
      shift
      ;;
    -h | --help)
      sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "unknown option: $1" >&2
      exit 2
      ;;
  esac
  shift
done

show() {
  printf '    $ %s\n' "$*"
}

header() { printf '\n==> %s\n' "$*"; }

if [[ $(uname -s) != Darwin ]]; then
  echo "bootstrap: this script bootstraps macOS machines" >&2
  exit 1
fi

header "macOS version"
sw_vers

header "Command line tools"
# Several builds need the SDK, and the installer is interactive, so it cannot be
# part of an unattended run.
if xcode-select -p >/dev/null 2>&1; then
  echo "    present: $(xcode-select -p)"
else
  echo "    missing. Run 'xcode-select --install', wait for it to finish, then"
  echo "    run this script again."
  exit 1
fi

header "Homebrew"
# Not optional. nix-darwin's Homebrew step skips itself when brew is absent, and
# the activation still succeeds, so a machine without it would silently end up
# with no casks and no App Store applications at all.
if [[ -x /opt/homebrew/bin/brew ]]; then
  echo "    present: $(/opt/homebrew/bin/brew --version | head -1)"
else
  echo "    not installed"
  show '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
  echo "    (the installer asks for the login password and needs network)"
  if ((dry)); then
    echo "    (dry run: would ask whether to install it here)"
  else
    read -r -p "    Install Homebrew now? [y/N] " reply
    if [[ $reply == [yY]* ]]; then
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    else
      echo "    Homebrew is required; stopping before activation." >&2
      exit 1
    fi
  fi
fi

header "Nix"
if command -v nix >/dev/null 2>&1; then
  echo "    present: $(nix --version)"
else
  echo "    not installed"
  show "curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install"
  if ((dry)); then
    echo "    (dry run: stopping here)"
    exit 0
  fi
  read -r -p "    Install Determinate Nix now? [y/N] " reply
  if [[ $reply == [yY]* ]]; then
    curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix |
      sh -s -- install
    # The installer writes its profile script but the current shell has not read
    # it, and `nix` is what everything below needs.
    # shellcheck disable=SC1091
    . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
  else
    echo "    skipped; nothing else can run without Nix" >&2
    exit 1
  fi
fi

header "1Password bootstrap"
brew_bin=/opt/homebrew/bin/brew
export PATH="/opt/homebrew/bin:$PATH"
if [[ ! -d /Applications/1Password.app ]]; then
  echo "    installing 1Password"
  show "$brew_bin install --cask 1password"
  if ((!dry)); then
    "$brew_bin" install --cask 1password
  fi
else
  echo "    present: /Applications/1Password.app"
fi
if ! command -v op >/dev/null 2>&1; then
  echo "    1Password CLI is not on PATH"
  show "$brew_bin install --cask 1password-cli"
  if ((!dry)); then
    "$brew_bin" install --cask 1password-cli
  fi
else
  echo "    present: $(op --version)"
fi
if ((dry)); then
  echo "    (dry run: would pause for 1Password sign-in)"
else
  echo "    Sign in to 1Password and enable:"
  echo "    Settings -> Developer -> Integrate with 1Password CLI"
  read -r -p "    Press Enter after 1Password sign-in is complete." _
  command -v op >/dev/null 2>&1 || {
    echo "bootstrap: 1Password CLI is still unavailable" >&2
    exit 1
  }
fi

header "Device profile"
# A profile is a directory under hosts/darwin, named after the machine's
# hostname, so a second Mac either sets its hostname to match one, or is told
# which profile to use: `scutil --set LocalHostName`, or --host.
if [[ -z $host ]]; then
  host=$(scutil --get LocalHostName 2>/dev/null || true)
fi
if [[ ! -d $repo/hosts/darwin/$host ]]; then
  echo "    no profile called '${host:-<empty>}'. Available:" >&2
  ls -1 "$repo/hosts/darwin" | sed 's/^/      /' >&2
  echo "    Either name this machine after one of them:" >&2
  echo "      sudo scutil --set LocalHostName deck" >&2
  echo "    or point this script at a profile:" >&2
  echo "      scripts/bootstrap.sh --host deck" >&2
  exit 1
fi
echo "    using hosts/darwin/$host"

header "Secrets identity"
age_identity="${SOPS_AGE_KEY_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt}"
if [[ -f $age_identity ]]; then
  echo "    age identity already exists"
elif [[ -n $recovery_bundle ]]; then
  show "scripts/secrets-bootstrap.sh --bundle $recovery_bundle"
  if ((dry)); then
    echo "    (dry run: would decrypt the recovery identity)"
  else
    "$repo/scripts/secrets-bootstrap.sh" --bundle "$recovery_bundle"
  fi
elif command -v op >/dev/null 2>&1; then
  if [[ -n $age_key_document ]]; then
    show "scripts/op-age-key.sh --document $age_key_document --vault $age_key_vault"
    op_args=(--document "$age_key_document" --vault "$age_key_vault")
  else
    show "scripts/op-age-key.sh --ref $age_key_ref"
    op_args=(--ref "$age_key_ref")
  fi
  if ((dry)); then
    echo "    (dry run: would fetch the age identity through 1Password CLI)"
  else
    "$repo/scripts/op-age-key.sh" "${op_args[@]}" --identity "$age_identity"
  fi
else
  echo "    no local age identity and no 1Password CLI"
  echo "    rerun with --recovery-bundle <path downloaded from 1Password>"
  exit 1
fi

header "First activation"
# switch.sh builds before it activates and calls sudo itself: do not wrap this
# script, or that one, in sudo.
show "scripts/switch.sh $host"
if ((dry)); then
  echo "    (dry run: stopping here)"
  exit 0
fi
"$repo/scripts/switch.sh" "$host"

header "Remaining manual steps"
cat <<'CHECKLIST'
    1. Sign in to the Mac App Store (mas needs it), Apple ID, and 1Password.
    2. Karabiner-Elements: approve its driver extension under System Settings ->
       General -> Login Items & Extensions -> Driver Extensions. The key
       remapping does nothing before that.
    3. Squirrel: log out and back in, then add it under System Settings ->
       Keyboard -> Input Sources, and click 重新部署 once.
    4. gh auth login -h github.com, for gh itself.
    5. App Store applications that are not in masApps (百度网盘) are installed
       by hand, from the store.
CHECKLIST
