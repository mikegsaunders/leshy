open
session=$("$leshy" ls | grep -oE '^[0-9]+' | head -1)
run "printf '\\033[c'; IFS= read -rsd c -t 1 a; IFS= read -rsd c -t 0.5 b; echo \"\${#b}\" > twice"
soon "a question is answered once" says twice 0
run 'stty size > size'
soon "the shell knows its size" test -s size
xdotool windowsize "$W" 700 400
sleep 0.6
run 'stty size > smaller'
soon "the session hears about a new size" eval 'test -s smaller && ! cmp -s size smaller'

run "python3 $here/agent.py typed"
soon "an agent draws the whole screen" test -e typed.ready
sleep 0.4
shot agent
kill "$window"; wait "$window" 2> /dev/null
soon "the session outlives the window" eval '"$leshy" ls | grep -q "^$session .*hidden"'
open
shot again
xdotool type hello; xdotool key q
soon "typing reaches the agent after coming back" grep -q hello typed
sleep 0.3
run 'exit'
soon "exit closes the window" gone "$window"
"$leshy" stop
