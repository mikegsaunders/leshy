agent=$HOME/agent.py
cp "$(dirname "$FELICITTY")/../../tests/window/agent.py" "$agent"
"$FELICITTY" server 2> "$pictures/server.log" &
server=$!
socket=$XDG_RUNTIME_DIR/felicitty/6-dev.sock
soon "a felicitty server starts" test -S "$socket"
python3 "$here/visitor.py" "$socket" create "$HOME"
session=$("$FELICITTY" ls | grep -oE '[0-9]{4,}' | head -1)
export FELICITTY_SOCKET=$socket

open attach
shot joined
run 'echo $X > said'
soon "it is the same shell" says said there
run 'stty size > size'
soon "it keeps the session's size" says size "30 100"
run "printf '\\033[c'; IFS= read -rsd c -t 1 a; IFS= read -rsd c -t 0.5 b; echo \"\${#b}\" > twice"
soon "a question is answered once" says twice 0
xdotool windowsize "$W" 700 400
sleep 0.6
run 'stty size > smaller'
soon "the session hears about a new size" eval 'test -s smaller && ! cmp -s size smaller'

run "python3 $agent typed"
soon "an agent draws the whole screen" test -e typed.ready
sleep 0.4
shot agent
kill "$window"; wait "$window" 2> /dev/null
soon "the session outlives the window" eval '"$FELICITTY" ls | grep -q "$session"'
open attach "$session"
shot again
xdotool type hello; xdotool key q
soon "typing reaches the agent after coming back" grep -q hello typed

kill "$window"; wait "$window" 2> /dev/null
python3 "$here/visitor.py" "$socket" watch "$session" &
other=$!
sleep 0.4
open attach
run 'stty size > shared'
soon "it takes the size of a window that was there first" says shared "35 120"
wide() { eval "$(xdotool getwindowgeometry --shell "$W")"; [ "$WIDTH" -gt 1000 ]; }
soon "and grows to show all of it" wide
shot shared
kill "$other"

run 'base64 -w 76 /dev/urandom | head -c 20000000 > big; touch made'
soon "a big file is ready" test -e made
run 'for i in 1 2 3; do s=$(date +%s%N); cat big; e=$(date +%s%N); echo $(((e - s) / 1000000)) >> took; sleep 0.3; done; touch end'
soon "twenty megabytes go by three times" test -e end
echo "ok printing took $(tr '\n' ' ' < took)ms"
run 'exit'
soon "exit closes the window" gone "$window"
kill "$server"
