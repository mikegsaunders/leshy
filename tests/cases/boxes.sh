"$FELICITTY" server 2> "$pictures/server.log" &
server=$!
socket=$XDG_RUNTIME_DIR/felicitty/6-dev.sock
soon "a felicitty server starts" test -S "$socket"
python3 "$here/visitor.py" "$socket" create "$HOME"
export FELICITTY_SOCKET=$socket
export PATH=$(dirname "$FELICITTY"):$PATH

open attach
run "$FELICITTY prepare 'read -p \"name: \" n; echo \$n > named' --why 'It needs your name.'; echo \$? > code"
sleep 2.2
shot asked
xdotool key Return
sleep 0.8
shot running
run mike
soon "a prepared command runs in its box" says named mike
soon "and says how it went" says code 0
sleep 0.8
run "$FELICITTY prepare 'touch wrong' --why 'to test'; echo \$? > code"
sleep 2.2
xdotool key Escape
soon "escape turns it down" says code 130
soon "without running it" test ! -e wrong
sleep 0.8
run "$FELICITTY beside 'echo watching; read x; echo \$x > typed; exec sleep 100'"
sleep 1.5
shot beside
xdotool key ctrl+alt+period
sleep 0.3
run hello
soon "ctrl+alt+. types in the pane beside" says typed hello
shot focused
xdotool key alt+w
sleep 0.6
shot alone
run 'stty size > size; echo main > main'
soon "alt+w closes it and typing goes back" says main main
kill "$window"
kill "$server"
