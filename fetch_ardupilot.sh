#!/usr/bin/env bash
# Resumable ArduPilot fetch for slow/unstable links.
# 1) tiny blobless clone (commits+trees only), 2) check out directory by directory
#    (each a small lazy fetch, retried on its own), 3) shallow-clone only the submodules SITL needs.
# Safe to re-run: finished pieces are kept.
set -uo pipefail
REPO=https://github.com/ArduPilot/ardupilot.git
DST=${1:-$HOME/ardupilot}
retry() { local n; for n in $(seq 1 12); do "$@" && return 0; echo "  retry $n/12 failed: $*"; sleep 15; done; return 1; }

git config --global http.version HTTP/1.1
git config --global http.lowSpeedLimit 1000
git config --global http.lowSpeedTime 60

if ! git -C "$DST" rev-parse HEAD >/dev/null 2>&1; then
  retry bash -c "rm -rf '$DST'; git clone --depth 1 --filter=blob:none --no-checkout $REPO '$DST'" || exit 1
fi
cd "$DST"

# Build list of chunks: every 2nd-level dir under big top-level dirs, plus top-level files/dirs.
mapfile -t chunks < <(
  for top in $(git ls-tree --name-only HEAD); do
    if [ "$(git cat-file -t HEAD:"$top")" = tree ] && [ "$(git ls-tree HEAD "$top/" | wc -l)" -gt 20 ]; then
      git ls-tree HEAD "$top/" | awk '$2!="commit"{print $4}'
    elif [ "$(git cat-file -t HEAD:"$top" 2>/dev/null)" != commit ]; then
      echo "$top"
    fi
  done)
total=${#chunks[@]}; i=0
for c in "${chunks[@]}"; do
  i=$((i+1))
  # pre-built firmware for real flight controllers: large and unused by SITL
  case "$c" in Tools/bootloaders*) continue ;; esac
  # a successful checkout adds the chunk to the index, so indexed == done
  [ -n "$(git ls-files -- "$c" | head -1)" ] && continue
  echo "[$i/$total] $c"
  retry git checkout HEAD -- "$c" || { echo "FAILED chunk $c"; exit 1; }
done
# final pass over top-level entries (everything except the skipped bootloaders)
for top in $(git ls-tree --name-only HEAD); do
  [ "$(git cat-file -t HEAD:"$top")" = commit ] && continue
  if [ "$top" = Tools ]; then
    for t in $(git ls-tree --name-only HEAD Tools/ | grep -v '^Tools/bootloaders$'); do
      [ -n "$(git ls-files -- "$t" | head -1)" ] || retry git checkout HEAD -- "$t" || exit 1
    done
  else
    [ -n "$(git ls-files -- "$top" | head -1)" ] || retry git checkout HEAD -- "$top" || exit 1
  fi
done
echo "source tree complete"

# Submodules SITL needs (ChibiOS, gbenchmark etc. are skipped — not used for SITL).
NEEDED='waf|mavlink|DroneCAN|gtest|lwip|littlefs|Micro-XRCE|Micro-CDR|libcanard|dronecan|pydronecan|DSDL'
for sm in $(git config -f .gitmodules --get-regexp 'submodule\..*\.path' | awk '{print $2}' | grep -E "$NEEDED"); do
  if [ -n "$(ls -A "$sm" 2>/dev/null)" ]; then continue; fi
  echo "submodule $sm"
  retry git submodule update --init --recursive --depth 1 -- "$sm" || { echo "FAILED submodule $sm"; exit 1; }
done
echo "FETCH_DONE"
