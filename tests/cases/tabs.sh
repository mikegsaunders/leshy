"$FELICITTY" server 2> "$pictures/server.log" &
server=$!
socket=$XDG_RUNTIME_DIR/felicitty/6-dev.sock
soon "a felicitty server starts" test -S "$socket"
mkdir -p blog shop
python3 "$here/visitor.py" "$socket" create "$HOME/blog"
export FELICITTY_SOCKET=$socket
count() { [ "$("$FELICITTY" ls | grep -cE '[0-9]{4,}')" = "$1" ]; }

open attach
run 'echo one > ../first'
soon "the first tab is typed into" says first one
xdotool key ctrl+bracketright
soon "ctrl+] opens a tab in felicitty" count 2
sleep 0.5
run 'pwd > ../where; cd ../shop'
soon "in the same folder" says where "$HOME/blog"
sleep 0.4
shot two
xdotool key alt+comma
sleep 0.4
run 'echo back > ../second'
soon "alt+, goes back to the first" eval 'says second back && [ -e blog ]'
run 'pwd > ../here'
soon "which is still where it was" says here "$HOME/blog"
xdotool key alt+period
sleep 0.3
run "(sleep 1; printf '\\a') &"
xdotool key alt+comma
sleep 1.6
shot wanted
xdotool key alt+slash
sleep 0.3
run 'pwd > ../belled'
soon "alt+/ goes to the tab that rang" says belled "$HOME/shop"

xdotool key alt+w
sleep 0.6
shot closed
run 'pwd > ../left'
soon "alt+w closes a tab" says left "$HOME/blog"
xdotool key alt+shift+w
sleep 0.8
run 'pwd > ../again'
soon "alt+shift+w brings it back" says again "$HOME/shop"

xdotool key ctrl+shift+space
sleep 0.5
shot picking
xdotool key Escape
run 'echo sudo apt install ripgrep; echo /tmp/a-place/notes.md'
sleep 0.4
xdotool key ctrl+shift+space
sleep 0.4
shot picked
xdotool key Escape
xdotool key ctrl+space
sleep 0.3
xdotool key Escape
xdotool key ctrl+equal ctrl+equal
sleep 0.4
shot zoomed
xdotool key ctrl+0
xdotool key alt+q
soon "alt+q hides the window" gone "$window"
soon "and its tabs carry on" count 2
open attach
sleep 0.6
shot returned
xdotool key alt+period
sleep 0.3
run 'pwd >> ../round'
sleep 0.3
xdotool key alt+period
sleep 0.3
run 'pwd >> ../round'
soon "they all come back in one window" eval '[ "$(sort -u round | wc -l)" = 2 ]'
kill "$window"
kill "$server"
