"$FELICITTY" server 2> "$pictures/server.log" &
server=$!
socket=$XDG_RUNTIME_DIR/felicitty/6-dev.sock
soon "a felicitty server starts" test -S "$socket"
far=$PLACE/far
mkdir -p "$far/.local/bin" -m 700 "$far/run" .ssh bin
ln -s "$FELICITTY" "$far/.local/bin/felicitty-dev"
printf 'Host far\n  HostName 10.0.0.1\nHost github.com\n  User git\n' > .ssh/config
cat > bin/ssh <<S
#!/bin/bash
echo "\$*" >> "$HOME/called"
[ ! -e "$HOME/broken" ] || { echo "ssh: connect to host far: No route to host" >&2; exit 255; }
case " \$* " in *" -O "*) exit 0;; esac
echo "Welcome to far" >&2
case "\${!#}" in *attach) echo "Welcome to far";; esac
[[ "\${!#}" = *attach ]] && echo \$\$ > "$HOME/ssh-pid"
export HOME=$far XDG_RUNTIME_DIR=$far/run
unset FELICITTY_SOCKET FELICITTY_SESSION
cd "$far"
exec bash -c "\${!#}"
S
printf '#!/bin/bash\necho "$@" >> %s/opened\n' "$HOME" > bin/xdg-open
chmod +x bin/ssh bin/xdg-open
mkdir -p .local/bin
ln -s "$FELICITTY" .local/bin/felicitty-dev
export PATH=$HOME/bin:$PATH
python3 "$here/visitor.py" "$socket" create "$HOME"
export FELICITTY_SOCKET=$socket

open attach
xdotool key ctrl+space
sleep 0.5
xdotool type far
sleep 0.4
shot chosen
xdotool key Return
soon "a machine is reached over ssh" grep -q attach called
sleep 2
run 'echo here > on-far'
soon "and typed into" says "$far/on-far" here
shot there
touch broken
kill "$(cat ssh-pid)"
sleep 1
shot away
rm broken
sleep 3
run 'echo again > came-back'
soon "a lost connection comes back" says "$far/came-back" again
shot back
printf '# From far\n\nIt was copied.\n' > "$far/notes.md"
run 'clear; echo ~/notes.md; echo http://localhost:3999/x'
sleep 0.6
eval "$(xdotool getwindowgeometry --shell "$W")"
xdotool mousemove --window "$W" 60 8 click 1
sleep 1.5
shot document
xdotool key alt+w
sleep 0.4
xdotool mousemove --window "$W" 60 28 click 1
soon "a port on the other machine is brought here" grep -q -- '-O forward -L 3999:localhost:3999 far' called
soon "and the link opens through it" grep -q 'http://localhost:3999/x' opened
xdotool key ctrl+Tab
sleep 0.4
run 'echo near > near'
soon "ctrl+tab goes to the other machine" says near near
kill "$window"
XDG_RUNTIME_DIR=$far/run HOME=$far "$FELICITTY" ls > "$pictures/far-ls"
pkill -P $$ -f 'felicitty-dev' 2> /dev/null
kill "$server"
