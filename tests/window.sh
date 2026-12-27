#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."

if [ -z "${PLACE:-}" ]; then
  rm -rf target/window
  mkdir -p target/window
  place=$(mktemp -d /tmp/leshy-window-XXXXXX)
  mkdir -m 700 "$place/run"
  mkdir -p "$place/home/.local/share" "$place/config"
  printf '[Wallet]\nEnabled=false\nFirst Use=false\n' > "$place/config/kwalletrc"
  printf 'PS1="$ "\n' > "$place/home/.bash_profile"
  [ ! -d "$HOME/.local/share/fonts" ] || ln -s "$HOME/.local/share/fonts" "$place/home/.local/share/fonts"
  trap 'rm -rf "$place"' EXIT
  env -i PATH="$PATH" USER="$USER" LANG="${LANG:-C.UTF-8}" SHELL=/bin/bash HOME="$place/home" \
    XDG_RUNTIME_DIR="$place/run" XDG_CONFIG_HOME="$place/config" PLACE="$place" ${LESHY:+LESHY="$LESHY"} \
    timeout 60 dbus-run-session kwin_wayland --virtual --no-lockscreen --width 1412 --height 950 \
    --exit-with-session "bash $PWD/tests/window.sh" > target/window/log 2>&1 < /dev/null
  grep -E '^(ok|not ok)' target/window/log
  [ -f "$place/passed" ]
  exit
fi

pictures=$PWD/target/window
leshy=${LESHY:-$PWD/target/leshy}
here=$PWD/tests
cd "$PLACE/home" || exit 1
exec 7> "$PLACE/display"
Xwayland -displayfd 7 -geometry 1412x950 -noreset 2> "$pictures/xwayland.log" &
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

"$leshy" 2> "$pictures/leshy.log" &
window=$!
soon "a window opens" find_window
sleep 0.8
xdotool windowfocus --sync "$W"
sleep 0.3
run 'echo hello > typed'
soon "typing reaches the shell" says typed hello
run "clear; cat $here/look.txt"
sleep 0.6
shot look
run 'stty size > before'
soon "the shell knows its size" test -s before
xdotool windowsize "$W" 900 500
sleep 0.6
run 'stty size > after'
soon "it hears about a new size" eval 'test -s after && ! cmp -s before after'
shot smaller
run 'base64 -w 76 /dev/urandom | head -c 20000000 > big; touch made'
soon "a big file is ready" test -e made
run 'for i in 1 2 3; do s=$(date +%s%N); cat big; e=$(date +%s%N); echo $(((e - s) / 1000000)) >> took; sleep 0.3; done; touch end'
soon "twenty megabytes go by three times" test -e end
echo "ok printing took $(tr '\n' ' ' < took)ms"
run 'clear'
sleep 1
ticks() { awk '{print $14 + $15}' "/proc/$window/stat"; }
from=$(ticks); sleep 4; echo "ok idle uses $(( ($(ticks) - from) / 4 ))% of a core, $(awk '/VmRSS/{print int($2/1024)}' "/proc/$window/status") MB"
run 'exit'
soon "exit closes the window" gone "$window"
kill "$screen" 2> /dev/null
[ $failures = 0 ] && touch "$PLACE/passed"
exit 0
