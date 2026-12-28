mkdir -p there work
cp "$leshy" there/leshy
leshy=$HOME/there/leshy
cd work

open
run 'KEPT=first; echo $FELICITTY_SESSION > ../one'
soon "a shell of our own knows its session" test -s ../one
xdotool key ctrl+bracketright
sleep 0.8
run 'KEPT=second; pwd > ../folder'
soon "a second tab opens in the same folder" says ../folder "$HOME/work"
run 'leshy prepare "echo ran > ../ran" --why "to see"; echo $? > ../code'
sleep 2.2
shot asked
xdotool key Return
soon "a prepared command runs" says ../ran ran
soon "and its answer comes back" says ../code 0
sleep 0.8
run 'leshy beside "echo here; sleep 50"'
sleep 1
shot beside
run 'leshy beside --read > ../read'
soon "what runs beside can be read" grep -q 'still running' ../read
run 'leshy beside --close'
sleep 0.3
run 'vim -u NONE -c "call setline(1, range(1, 99))" -c "set mouse=a"'
sleep 0.8
xdotool key alt+q
soon "hiding closes the window" gone "$window"
"$leshy" ls > ../left
soon "and its two shells carry on" eval '[ "$(grep -c hidden ../left)" = 2 ]'

mv ../there/leshy ../there/before
cp ../there/before ../there/leshy
touch -d '1 hour ago' ../there/leshy
open
sleep 0.5
shot back
xdotool type ':q!'
xdotool key Return
sleep 0.5
run 'echo $KEPT > ../second'
soon "a new build brings the tabs back, starting at the last used" says ../second second
shot uncovered
xdotool key alt+comma
sleep 0.4
run 'echo $KEPT > ../first'
soon "and the other one" says ../first first
soon "the new build is what runs" eval '[ "$(readlink /proc/$(pgrep -of "^$HOME/there/leshy server")/exe)" = "$HOME/there/leshy" ]'
xdotool key alt+w
sleep 0.4
shot closed
xdotool key alt+shift+w
sleep 0.6
run 'echo $KEPT again > ../again'
soon "a closed tab comes back" says ../again "first again"
width=$(xdotool getwindowgeometry "$W" | grep Geometry)
kill -9 $(pgrep -f "$HOME/there/leshy server")
sleep 2.5
run 'pwd > ../after'
soon "a server that died is started again with its tabs" says ../after "$HOME/work"
soon "in a window of the same size" eval '[ "$(xdotool getwindowgeometry "$W" | grep Geometry)" = "$width" ]'
shot restarted
kill "$window"; wait "$window" 2> /dev/null
"$leshy" stop
soon "stopping ends every shell" eval '! pgrep -f "$HOME/there/leshy server"'
