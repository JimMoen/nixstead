#!/usr/bin/env bash
# Show what a running `darwin-rebuild switch` is doing, from a second terminal.
#
#   scripts/watch-install.sh
#
# Why this exists: nix-darwin calls `brew bundle` without `--verbose`, and `mas`
# prints nothing while an App Store download is in flight, so the switch window
# can look frozen for minutes at a time. This reads state only — it changes
# nothing — and prints the two things that actually move: Homebrew's partial
# downloads and whatever bundle just appeared in /Applications.
set -euo pipefail

brew_cache="$HOME/Library/Caches/Homebrew/downloads"
interval=2

human() {
  awk -v b="${1:-0}" 'BEGIN {
    split("B KB MB GB", unit, " ")
    i = 1
    while (b >= 1024 && i < 4) { b /= 1024; i++ }
    printf (i == 1 ? "%d %s" : "%.1f %s"), b, unit[i]
  }'
}

prev_path=""
prev_size=0
prev_time=0

while true; do
  now=$(date +%s)
  clear 2>/dev/null || printf '\033[2J\033[H'
  printf 'install watcher  %s\n' "$(date '+%H:%M:%S')"
  printf 'reads state only; ctrl-c to stop\n\n'

  running=""
  for p in darwin-rebuild nix brew mas storedownloadd; do
    if pgrep -qx "$p" >/dev/null 2>&1; then running="$running $p"; fi
  done
  printf 'running:%s\n' "${running:- (nothing)}"

  printf '\nHomebrew downloads in flight\n'
  in_flight=0
  for f in "$brew_cache"/*.incomplete; do
    if [ ! -e "$f" ]; then continue; fi
    in_flight=1
    size=$(stat -f %z "$f" 2>/dev/null || echo 0)
    rate=""
    if [ "$f" = "$prev_path" ] && [ "$now" -gt "$prev_time" ] && [ "$size" -gt "$prev_size" ]; then
      rate="  $(human $(( (size - prev_size) / (now - prev_time) )))/s"
    fi
    printf '  %s  %s%s\n' "$(human "$size")" "$(basename "$f" .incomplete | cut -c1-52)" "$rate"
    prev_path="$f"
    prev_size="$size"
    prev_time="$now"
  done
  if [ "$in_flight" -eq 0 ]; then printf '  (nothing downloading)\n'; fi

  printf '\nApp Store phase\n'
  if pgrep -qx mas >/dev/null 2>&1; then
    printf '  mas is installing (Apple reports no per-app percentage to any CLI)\n'
  else
    printf '  mas is idle\n'
  fi

  printf '\nNewest bundles in /Applications\n'
  ls -lt /Applications 2>/dev/null | awk 'NR > 1 && NR < 7 { printf "  %s %s %s  %s\n", $6, $7, $8, $9 }'

  printf '\ncasks brew knows about: %s\n' "$(ls -1 /opt/homebrew/Caskroom 2>/dev/null | wc -l | tr -d ' ')"

  sleep "$interval"
done
