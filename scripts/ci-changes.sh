#!/usr/bin/env bash
# Select flake checks for the files changed between two commits.
#
# CI uses this to avoid building every host for unrelated changes. The script
# writes `matrix` and `any` to GITHUB_OUTPUT when it is set, and always prints
# the matrix JSON to stdout.
#
#   scripts/ci-changes.sh [base]   # default: origin/main
#
# Environment:
#   CI_BASE_SHA  Base commit or ref. Empty means run every check.
#   CI_HEAD_SHA  Head commit or ref. Default: HEAD.
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

if [[ -n ${CI_BASE_SHA+x} ]]; then
  base=$CI_BASE_SHA
elif (($#)); then
  base=$1
else
  base=origin/main
fi
head=${CI_HEAD_SHA:-HEAD}

all=0
darwin_hosts=()
nixos_hosts=()

is_zero_sha() {
  case "$1" in
    *[!0]*) return 1 ;;
    *) return 0 ;;
  esac
}

discover_hosts() {
  local platform=$1 dir
  for dir in "hosts/$platform"/*/; do
    [[ -d $dir ]] || continue
    basename "$dir"
  done
}

add_host() {
  local platform=$1 host=$2
  if [[ ! -d "hosts/$platform/$host" ]]; then
    all=1
    return
  fi
  if [[ $platform == darwin ]]; then
    darwin_hosts+=("$host")
  else
    nixos_hosts+=("$host")
  fi
}

add_all() {
  local platform=$1 host
  while IFS= read -r host; do
    [[ -n $host ]] || continue
    add_host "$platform" "$host"
  done < <(discover_hosts "$platform")
}

dedupe() {
  if (($# == 0)); then
    return 0
  fi
  printf '%s\n' "$@" | sort -u
}

if [[ -z $base ]] || is_zero_sha "$base"; then
  all=1
elif ! merge_base=$(git merge-base "$base" "$head" 2>/dev/null); then
  echo "ci-changes: cannot find merge base for $base and $head; running all checks" >&2
  all=1
else
  while IFS= read -r -d '' path; do
    case "$path" in
      # CI, hooks, scripts, and documentation do not affect flake outputs.
      AGENTS.md | README.md | LICENSE | LICENSE.* | .doc/* | .archive/* | .githooks/* | .github/* | scripts/* | setup-sbctl-keys.sh | .gitignore | .gitattributes | .editorconfig)
        ;;
      hosts/darwin/*)
        rest=${path#hosts/darwin/}
        if [[ $rest == */* ]]; then
          add_host darwin "${rest%%/*}"
        else
          all=1
        fi
        ;;
      hosts/nixos/*)
        rest=${path#hosts/nixos/}
        if [[ $rest == */* ]]; then
          add_host nixos "${rest%%/*}"
        else
          all=1
        fi
        ;;
      hosts/*)
        all=1
        ;;
      modules/darwin/* | hm-modules/darwin/* | config/karabiner/*)
        add_all darwin
        ;;
      modules/nixos/* | hm-modules/nixos/*)
        add_all nixos
        ;;
      modules/* | hm-modules/* | config/*)
        all=1
        ;;
      *)
        all=1
        ;;
    esac
    if ((all)); then
      break
    fi
  done < <(git diff --name-only -z "$merge_base" "$head")
fi

darwin_selected=()
nixos_selected=()

if ((all)); then
  while IFS= read -r host; do
    [[ -n $host ]] || continue
    darwin_selected+=("$host")
  done < <(discover_hosts darwin)
  while IFS= read -r host; do
    [[ -n $host ]] || continue
    nixos_selected+=("$host")
  done < <(discover_hosts nixos)
else
  if ((${#darwin_hosts[@]})); then
    while IFS= read -r host; do
      [[ -n $host ]] || continue
      darwin_selected+=("$host")
    done < <(dedupe "${darwin_hosts[@]}")
  fi
  if ((${#nixos_hosts[@]})); then
    while IFS= read -r host; do
      [[ -n $host ]] || continue
      nixos_selected+=("$host")
    done < <(dedupe "${nixos_hosts[@]}")
  fi
fi

matrix='['
separator=''

append_check() {
  local os=$1 system=$2 check=$3
  matrix+="${separator}{\"os\":\"$os\",\"system\":\"$system\",\"check\":\"$check\"}"
  separator=','
}

if ((${#darwin_selected[@]})); then
  for host in "${darwin_selected[@]}"; do
    append_check macos-latest aarch64-darwin "darwin-$host"
  done
fi

if ((${#nixos_selected[@]})); then
  for host in "${nixos_selected[@]}"; do
    append_check ubuntu-latest x86_64-linux "nixos-$host"
  done
fi

matrix+=']'
any=false
if [[ $matrix != '[]' ]]; then
  any=true
fi

printf '%s\n' "$matrix"
if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  {
    printf 'matrix=%s\n' "$matrix"
    printf 'any=%s\n' "$any"
  } >> "$GITHUB_OUTPUT"
fi
