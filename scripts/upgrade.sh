#!/usr/bin/env bash
# Bring every channel this macOS machine gets software from up to date.
#
#   scripts/upgrade.sh                every channel except the ones that reboot
#   scripts/upgrade.sh --dry-run      print what would run, change nothing
#   scripts/upgrade.sh --with-system  also upgrade Determinate Nix and macOS
#
# There is no single upgrade command, because the channels are independent:
# Nix is pinned by flake.lock, Homebrew keeps no history, the App Store belongs
# to Apple, and mise owns the language runtimes.
#
# App Store applications that are not in `masApps` (百度网盘) are invisible to
# `mas`.
#
# Order: the Nix layer goes first because it installs the binaries used by the
# other channels. Homebrew, the App Store, and mise follow independently.
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

dry=0
with_system=0
failures=()

while (($#)); do
  case "$1" in
    -n | --dry-run) dry=1 ;;
    --with-system) with_system=1 ;;
    -h | --help)
      sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "unknown option: $1" >&2
      exit 2
      ;;
  esac
  shift
done

have() { command -v "$1" >/dev/null 2>&1; }

brew_bin=$(command -v brew || true)
if [[ -z $brew_bin && -x /opt/homebrew/bin/brew ]]; then
  brew_bin=/opt/homebrew/bin/brew
fi

header() { printf '\n==> %s\n' "$*"; }

# Prints a command and runs it, unless --dry-run was given. A failure is
# recorded rather than fatal: the channels share nothing, so a cask that refuses
# to be replaced must not stop mise from upgrading.
step() {
  printf '    $ %s\n' "$*"
  ((dry)) && return 0
  if "$@"; then
    return 0
  fi
  printf '    ^ failed, continuing\n' >&2
  failures+=("$*")
}

header "Nix layer: pinned inputs"
if ((dry)); then
  printf '    $ nix flake update\n'
  printf '    $ scripts/switch.sh\n'
else
  # flake.lock is committed, so the update is reviewable afterwards and
  # revertable with `git checkout -- flake.lock`.
  nix flake update
  git --no-pager diff --stat flake.lock
  # Deliberately fatal: if the foundation does not build, stop here rather than
  # changing the rest of the machine underneath it.
  "$repo/scripts/switch.sh"
fi

header "Homebrew: formulae and casks"
if [[ -n $brew_bin ]]; then
  step "$brew_bin" update
  step "$brew_bin" upgrade
  # --greedy is needed for the casks that are marked `auto_updates`: brew leaves
  # them out of `brew outdated` otherwise. Casks that install from a .pkg
  # (karabiner-elements, microsoft-teams, tailscale-app) ask for sudo, which the
  # PAM module answers with Touch ID, and they fail while the application they
  # replace is running.
  step "$brew_bin" upgrade --cask --greedy
else
  printf '    brew not found, skipping\n'
fi

header "App Store (mas)"
if have mas; then
  # Needs a signed-in App Store and a GUI session; the first launch of an
  # upgraded app may still ask for a click.
  step mas upgrade
else
  printf '    mas not found, skipping\n'
fi

header "mise: language runtimes"
if have mise; then
  # Only versions matching the declared requirement. The global config is a
  # read-only symlink into the Nix store, so `mise use -g` and
  # `mise upgrade --bump` cannot write to it. Change the tool set in the module
  # instead.
  step mise upgrade
  step mise prune
else
  printf '    mise not found, skipping\n'
fi

header "Cleanup"
if [[ -n $brew_bin ]]; then
  step "$brew_bin" cleanup
fi
# Without --delete-older-than this only removes what nothing references, so the
# generations that make `darwin-rebuild --rollback` work stay intact.
step nix-collect-garbage

if ((with_system)); then
  header "System"
  # Determinate Nix ships its own updater; this is the distribution, not the
  # packages, which flake.lock pins.
  step sudo determinate-nixd upgrade
  # Last, because it restarts the machine.
  step sudo softwareupdate --install --all --restart
else
  header "Not covered: Determinate Nix and macOS itself"
  printf '    re-run with --with-system, or by hand:\n'
  printf '    $ sudo determinate-nixd upgrade\n'
  printf '    $ sudo softwareupdate --install --all --restart\n'
fi

if ((${#failures[@]})); then
  header "Failed steps"
  printf '    %s\n' "${failures[@]}"
  exit 1
fi

header "Still manual"
printf '    App Store apps that are not in masApps: 百度网盘 (update in the App Store)\n'
if ((!dry)); then
  printf '    review the lock changes, then commit:\n'
  printf '    $ git diff flake.lock\n'
fi
