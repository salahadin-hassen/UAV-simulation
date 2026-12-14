#!/usr/bin/env bash
# Linux/macOS alternative to download_windows.ps1. Run from inside the jit_offline folder:
#   bash download_linux_mac.sh
# Safe to re-run: finished files are skipped.
cd "$(dirname "$0")"
fetch() {  # list outdir
  mkdir -p "$2"
  while IFS=$'\t' read -r url name; do
    [ -z "$url" ] && continue
    [ -s "$2/$name" ] && continue
    echo "$name"
    curl -fL --retry 5 --retry-delay 3 -o "$2/$name.part" "$url" && mv "$2/$name.part" "$2/$name" || echo "FAILED $name"
  done < "$1"
}
fetch deb_list.tsv debs
fetch extra_list.tsv extra
echo "DONE - copy the whole jit_offline folder back to the WSL computer's Downloads folder."
