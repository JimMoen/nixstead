#!/usr/bin/env bash
# Rebuild this machine's configuration and, unless told otherwise, activate it.
#
#   scripts/switch.sh                 build, then switch (sudo asks for a password)
#   scripts/switch.sh --build-only    build only; the running system is untouched
#   scripts/switch.sh deck            act on a named device profile in this repo
#
# It exists for two reasons: the raw command is long and easy to mistype, and it
# always builds first, so a broken edit is caught before the running system is
# touched.
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mode=switch
host=""

while (($#)); do
  case "$1" in
    -b | --build-only) mode=build ;;
    -h | --help)
      sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) host=$1 ;;
  esac
  shift
done

case "$(uname -s)" in
  Darwin)
    platform=darwin
    configuration_attr=darwinConfigurations
    build_attr=system
    default_host=$(scutil --get LocalHostName 2>/dev/null || true)
    ;;
  Linux)
    platform=nixos
    configuration_attr=nixosConfigurations
    build_attr=config.system.build.toplevel
    default_host=$(hostname -s 2>/dev/null || uname -n)
    ;;
  *)
    echo "unsupported platform: $(uname -s)" >&2
    exit 1
    ;;
esac

# A device profile is a directory under hosts/<platform>/, named after its
# hostname.
if [[ -z $host ]]; then
  host=$default_host
fi

if [[ ! -d $repo/hosts/$platform/$host ]]; then
  echo "no profile for '${host:-<empty>}'. Available profiles:" >&2
  ls -1 "$repo/hosts/$platform" >&2
  exit 1
fi

cd "$repo"

# A flake only sees the files git knows about, so an untracked module would be
# silently missing from the build. Modified tracked files are picked up, so they
# are not a problem.
if [[ -n $(git ls-files --others --exclude-standard) ]]; then
  echo "error: git does not track these files, so the build cannot see them:" >&2
  git ls-files --others --exclude-standard >&2
  echo "run 'git add' on them first, then try again" >&2
  exit 1
fi

# The configuration refers to files needing a stable, writable absolute path
# through this view. It is a user-local symlink, so the checkout path cannot
# leak into the public repository.
runtime_view="$HOME/.config/nixstead"
if [[ -e $runtime_view && ! -L $runtime_view ]]; then
  echo "error: $runtime_view exists and is not a symlink" >&2
  echo "move it aside before switching" >&2
  exit 1
fi
mkdir -p "$(dirname "$runtime_view")"
ln -sfn "$repo" "$runtime_view"

echo "==> host:   $host"
echo "==> build:  .#$configuration_attr.$host.$build_attr"
nix build --no-link ".#$configuration_attr.$host.$build_attr"

if [[ $mode == build ]]; then
  echo "==> built; the running system is unchanged"
  exit 0
fi

echo "==> switch: activating as root"
case "$platform" in
  darwin)
    # Prefer the installed darwin-rebuild. On a fresh machine, use the package
    # exported by this flake so flake.lock determines the revision.
    if rebuild=$(command -v darwin-rebuild); then
      sudo "$rebuild" switch --flake "$repo#$host"
    else
      sudo nix run "$repo#darwin-rebuild" -- switch --flake "$repo#$host"
    fi
    ;;
  nixos)
    sudo nixos-rebuild switch --flake "$repo#$host"
    ;;
esac
