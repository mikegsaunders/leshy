mkdir -p blog shop
cd blog

open
run 'echo one > ../first'
soon "the first tab is typed into" says ../first one
xdotool key ctrl+bracketright
soon "ctrl+] opens a tab" sessions 2
sleep 0.5
run 'pwd > ../where; cd ../shop'
soon "in the same folder" says ../where "$HOME/blog"
sleep 0.4
shot two
eval "$(xdotool getwindowgeometry --shell "$W")"
shape() { xdotool mousemove --window "$W" "$1" "$2"; sleep 0.4; python3 "$here/pointer.py"; }
over_shell=$(shape 300 300) over_tab=$(shape 105 $((HEIGHT - 9))) over_name=$(shape 30 $((HEIGHT - 9))) over_bar=$(shape $((WIDTH - 40)) $((HEIGHT - 9)))
echo "pointers $over_shell $over_tab $over_name $over_bar"
soon "the pointer becomes a hand over a tab, and over a machine" eval '[ "$over_tab" != "$over_shell" ] && [ "$over_tab" != "$over_bar" ] && [ "$over_tab" = "$over_name" ]'
soon "and only over what can be clicked" test "$over_bar" != "$over_shell"
xdotool key ctrl+space
sleep 0.5
over_entry=$(shape $((WIDTH / 2)) $((HEIGHT / 3))) over_edge=$(shape 105 $((HEIGHT - 9)))
soon "and over the palette's entries" eval '[ "$over_entry" = "$over_tab" ] && [ "$over_edge" = "$over_bar" ]'
xdotool key Escape
sleep 0.3
xdotool key alt+comma
sleep 0.4
run 'echo back > ../second'
soon "alt+, goes back to the first" says ../second back
run 'pwd > ../here'
soon "which is still where it was" says ../here "$HOME/blog"
xdotool key alt+period
sleep 0.3
run "(sleep 1; printf '\\a') &"
xdotool key alt+comma
sleep 1.6
shot wanted
xdotool key alt+slash
sleep 0.3
run 'pwd > ../belled'
soon "alt+/ goes to the tab that rang" says ../belled "$HOME/shop"

xdotool key alt+w
sleep 0.6
shot closed
run 'pwd > ../left'
soon "alt+w closes a tab" says ../left "$HOME/blog"
xdotool key alt+shift+w
sleep 0.8
run 'pwd > ../again'
soon "alt+shift+w brings it back" says ../again "$HOME/shop"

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
soon "and its tabs carry on" sessions 2
open
sleep 0.6
shot returned
xdotool key alt+period
sleep 0.3
run 'pwd >> ../round'
sleep 0.3
xdotool key alt+period
sleep 0.3
run 'pwd >> ../round'
soon "they all come back in one window" eval '[ "$(sort -u ../round | wc -l)" = 2 ]'
kill "$window"
"$leshy" stop
