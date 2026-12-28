mkdir -p there bin .ssh
cp "$FELICITTY" there/felicitty
touch -d '1 hour ago' there/felicitty
"$HOME/there/felicitty" server 2> "$pictures/server.log" &
server=$!
socket=$(for _ in $(seq 50); do ls "$XDG_RUNTIME_DIR"/felicitty/6*.sock 2> /dev/null && break; sleep 0.1; done)
soon "a felicitty server starts" test -S "$socket"
python3 "$here/visitor.py" "$socket" create "$HOME"
export FELICITTY_SOCKET=$socket
printf 'Host old\n' > .ssh/config
cat > bin/ssh <<S
#!/bin/bash
case "\${!#}" in *attach) echo "bash: line 1: exec: felicitty: not found" >&2; exit 127;; esac
echo "\$*" >> "$HOME/called"
exec bash --norc
S
chmod +x bin/ssh
export PATH=$HOME/bin:$PATH

open attach
run 'KEPT=yes'
sleep 0.3
xdotool key alt+q
soon "leshy hides" gone "$window"
sleep 0.5
cp "$FELICITTY" new && mv new there/felicitty
timeout 5 python3 "$here/visitor.py" "$socket" renew "$HOME/there/felicitty" > "$pictures/renewed" 2>&1
soon "felicitty moves to its new build" grep -q moving "$pictures/renewed"
sleep 1
open attach
run 'echo $KEPT > after'
soon "leshy comes back after felicitty updates itself" says after yes
shot updated
kill "$window"; wait "$window" 2> /dev/null

unset FELICITTY_SOCKET
open
xdotool key ctrl+space
sleep 0.4
xdotool type old
sleep 0.2
xdotool key Return
sleep 1.5
run 'echo plain > plain'
soon "a machine without felicitty gets plain ssh" eval 'says plain plain && grep -qx old called'
shot plain
kill "$window"
kill "$server"
