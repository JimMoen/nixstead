#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
shopt -s nocasematch

# The hook passes its staged snapshot. CI checks the working tree.
root=${1:-.}
# Run Git in the snapshot so --eol reads its files and .gitattributes.
git_dir=$(git rev-parse --absolute-git-dir)
index=$(git rev-parse --path-format=absolute --git-path index)
GIT_INDEX_FILE="$index" git -C "$root" --git-dir="$git_dir" --work-tree=. ls-files --eol -z | (
  status=0
  while IFS= read -r -d '' entry; do
    info=${entry%%$'\t'*}
    path=${entry#*$'\t'}
    file=$root/$path
    [[ -f $file && ! -L $file && -s $file ]] || continue
    [[ $info == *w/-text* || $info == *attr/-text* ]] && continue

    # Skip assets and packaged tools even when Git detects text.
    case "$path" in
      *.png | *.jpg | *.jpeg | *.gif | *.bmp | *.ico | *.svg | *.webp | *.pdf) continue ;;
      *.jks | *.p12 | *.pem | *.crt | *.key | *.p7b | *.p7c) continue ;;
      *.avro | *.parquet | *.db | *.sqlite | *.sqlite3) continue ;;
      *.tar | *.zip | *.gz | *.bz2 | *.xz | *.7z) continue ;;
      *.so | *.dll | *.dylib | *.a | *.lib) continue ;;
      *.exe | *.bin | *.app | *.dmg | *.pkg | *.deb | *.rpm) continue ;;
      *.woff | *.woff2 | *.ttf | *.otf | *.eot) continue ;;
      rebar3 | */rebar3 | scripts/erlfmt) continue ;;
    esac

    # Command substitution strips a trailing LF, including the LF in CRLF.
    last=$(tail -c 1 "$file")
    if [[ -n $last ]]; then
      printf 'Missing final newline in %q\n' "$path" >&2
      status=1
    fi
  done
  exit "$status"
)
