lady=$(getent passwd "$USER" | cut -d: -f6)/.local/share/ladybird
if [ ! -x "$lady/AppRun" ]; then
  echo "ok skipped, as Ladybird isn't installed"
  return
fi
mkdir -p bin
printf '#!/bin/sh\nexec "%s/AppRun" "$@"\n' "$lady" > bin/ladybird
chmod +x bin/ladybird
export PATH=$HOME/bin:$PATH
python3 "$here/site.py" "$PLACE/port" &
site=$!
soon "the site starts" test -s "$PLACE/port"
port=$(cat "$PLACE/port")
visits() { grep -cx "$1" "$PLACE/port.seen"; }
visited() { [ "$(visits "$1")" -ge "$2" ]; }
drawing() { pgrep -f "headless=terminal.*$XDG_RUNTIME_DIR/leshy/pages" > /dev/null; }
tidied() { ! drawing && [ -z "$(ls "$XDG_RUNTIME_DIR/leshy/pages")" ]; }

open
run "$leshy browse $port > asked"
soon "a page is asked for" says asked "asked the window to show it beside this session"
soon "and visited" visited / 1
run 'echo here > after'
soon "the keyboard stays with the shell" says after here
sleep 1.5
shot page
xdotool key ctrl+alt+period
sleep 0.3
xdotool key Tab Tab Tab Return
soon "the keyboard works the page once it has it" visited /next 1
sleep 0.8
shot next
xdotool key ctrl+space
sleep 0.4
xdotool type "localhost:$port/typed"
sleep 0.3
shot typed
xdotool key Return
soon "an address typed in the palette takes its place" visited /typed 1
sleep 1
shot replaced
eval "$(xdotool getwindowgeometry --shell "$W")"
xdotool key alt+w
soon "Alt+W ends the page and leaves nothing behind" tidied
run 'echo closed > after'
soon "and keeps the tab" says after closed
run "$leshy browse localhost:$port/again"
soon "it opens again" visited /again 1
kill "$window"
soon "hiding the window ends the page" tidied
"$leshy" stop
kill "$site"
