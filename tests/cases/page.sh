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
control() { grep -ohP 'listening on port \K[0-9]+' "/tmp/ladybird-terminal-$(cat "$XDG_RUNTIME_DIR"/leshy/pages/*/pid)"-*; }
soon "the page can be controlled" control
soon "but only by leshy" eval '[ -n "$(control)" ] && ! (: < "/dev/tcp/127.0.0.1/$(control)") 2> /dev/null'
sleep 1.5
shot page
shape() { xdotool mousemove --window "$W" "$1" "$2"; sleep 0.5; python3 "$here/pointer.py"; }
arrow=$(shape 900 400) hand=$(shape 725 116) typing=$(shape 860 38) shell=$(shape 200 300)
echo "$arrow $hand $typing $shell"
soon "the pointer becomes a hand over a link" test "$arrow" != "$hand"
soon "and a text pointer over a field, as over the shell" eval '[ "$typing" = "$shell" ] && [ "$typing" != "$arrow" ] && [ "$typing" != "$hand" ]'
xdotool key ctrl+alt+period
sleep 0.3
xdotool key Tab Tab Tab Return
soon "the keyboard works the page once it has it" visited /next 1
sleep 0.8
shot next
xdotool key ctrl+l
sleep 0.5
shot going
xdotool key Escape
sleep 0.3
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
