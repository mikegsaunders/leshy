#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."

if [ $# = 0 ]; then
  running=()
  for case in tests/cases/*.sh; do
    bash "$0" "$(basename "$case" .sh)" & running+=($!)
  done
  failed=0
  for one in "${running[@]}"; do wait "$one" || failed=1; done
  exit $failed
fi
name=$1
case $name in slow | wayland | scaled | place | peer | drop) : "${ACROSS:=1920}" "${DOWN:=1200}" ;; esac

if [ -z "${PLACE:-}" ]; then
  screens=1
  [ "$name" != place ] || screens=2
  rm -rf "target/window/$name${TRY:-}"
  mkdir -p "target/window/$name${TRY:-}"
  place=$(mktemp -d /tmp/leshy-window-XXXXXX)
  mkdir -m 700 "$place/run"
  mkdir -p "$place/home/.local/share" "$place/config"
  printf '[Wallet]\nEnabled=false\nFirst Use=false\n' > "$place/config/kwalletrc"
  printf 'PS1="$ "\n' > "$place/home/.bash_profile"
  mkdir "$place/home/.local/share/fonts"
  for fonts in "$HOME/.local/share/fonts" "$PWD/target/fonts"; do
    [ ! -d "$fonts" ] || ln -s "$fonts" "$place/home/.local/share/fonts/$(basename "$(dirname "$fonts")")"
  done
  tidy() {
    for one in $(grep -lsaz "^PLACE=$place\$" /proc/[0-9]*/environ); do
      one=${one#/proc/}
      kill "${one%/environ}" 2> /dev/null
    done
    rm -rf "$place"
  }
  trap tidy EXIT
  env -i PATH="$PATH" USER="$USER" LANG="${LANG:-C.UTF-8}" SHELL=/bin/bash HOME="$place/home" \
    XDG_RUNTIME_DIR="$place/run" XDG_CONFIG_HOME="$place/config" KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 PLACE="$place" ${LESHY:+LESHY="$LESHY"} TRY="${TRY:-}" ACROSS="${ACROSS:-}" DOWN="${DOWN:-}" \
    timeout 60 dbus-run-session kwin_wayland --virtual --no-lockscreen --width "${ACROSS:-1412}" --height "${DOWN:-950}" --output-count "$screens" \
    --exit-with-session "bash $PWD/tests/window.sh $name" > "target/window/$name${TRY:-}/log" 2>&1 < /dev/null
  grep -E '^(ok|not ok)' "target/window/$name${TRY:-}/log" | sed "s/^/$name: /"
  [ -f "$place/passed" ]
  exit
fi

pictures=$PWD/target/window/$name${TRY:-}
leshy=${LESHY:-$PWD/target/leshy}
here=$PWD/tests
cd "$PLACE/home" || exit 1
exec 7> "$PLACE/display"
Xwayland -displayfd 7 -geometry "${ACROSS:-1412}x${DOWN:-950}" -noreset 2> "$pictures/xwayland.log" &
screen=$!
for _ in $(seq 100); do [ -s "$PLACE/display" ] && break; sleep 0.05; done
DISPLAY=:$(tr -d '\n' < "$PLACE/display")
export DISPLAY
unset WAYLAND_DISPLAY
setxkbmap gb 2> /dev/null

failures=0
soon() {
  local what=$1
  shift
  for _ in $(seq 60); do
    if "$@" > /dev/null 2>&1; then echo "ok $what"; return 0; fi
    sleep 0.1
  done
  echo "not ok $what"
  failures=$((failures + 1))
}
find_window() { W=$(xdotool search --onlyvisible --name . 2> /dev/null | tail -1); [ -n "$W" ]; }
says() { [ "$(cat "$1" 2> /dev/null)" = "$2" ]; }
gone() { ! kill -0 "$1" 2> /dev/null; }
run() { xdotool type --delay 8 -- "$1"; xdotool key Return; }
shot() { import -window "$W" "$pictures/$1.png" 2> /dev/null; }

sessions() { [ "$("$leshy" ls | grep -cE "^[0-9]+")" = "$1" ]; }

open() {
  "$leshy" "$@" 2>> "$pictures/leshy.log" &
  window=$!
  W=
  soon "a window opens" find_window
  sleep 0.8
  xdotool windowfocus --sync "$W"
  sleep 0.3
}

. "$here/cases/$name.sh"

kill "$screen" 2> /dev/null
[ $failures = 0 ] && touch "$PLACE/passed"
exit 0
