#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."

[ $# -ge 1 ] || { echo "usage: tests/race.sh terminal [terminal ...]" >&2; exit 2; }
out=$PWD/target/race/$(date +%Y%m%d-%H%M%S)
mkdir -p "$out"
for round in $(seq "${ROUNDS:-2}"); do
  for terminal in "$@"; do
    name=$(basename "$terminal")
    place=$(mktemp -d /tmp/race-XXXXXX) || exit 1
    mkdir -m 700 "$place/run"
    mkdir -p "$place/home/.local/share" "$place/config" "$place/state"
    printf '[Wallet]\nEnabled=false\nFirst Use=false\n' > "$place/config/kwalletrc"
    [ ! -d "$HOME/.local/share/fonts" ] || ln -s "$HOME/.local/share/fonts" "$place/home/.local/share/fonts"
    env -i PATH="$PATH" USER="$USER" LANG="${LANG:-C.UTF-8}" SHELL=/bin/bash HOME="$place/home" PLACE="$place" ONLY="${ONLY:-open keys print agent pictures alone}" \
      XDG_RUNTIME_DIR="$place/run" XDG_CONFIG_HOME="$place/config" XDG_STATE_HOME="$place/state" \
      timeout 90 dbus-run-session kwin_wayland --virtual --no-lockscreen --width 1412 --height 950 \
      --exit-with-session "python3 $PWD/tests/race.py $(realpath "$terminal") $out/$name-$round" \
      > "$out/$name-$round.log" 2>&1 < /dev/null
    for one in $(grep -lsaz "^PLACE=$place\$" /proc/[0-9]*/environ); do
      one=${one#/proc/}
      kill "${one%/environ}" 2> /dev/null
    done
    rm -rf "${place:?}"
  done
done
python3 tests/race.py --compare "$out"
echo "in $out"
