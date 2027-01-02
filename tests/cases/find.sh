open
run 'for n in $(seq 300); do echo "line $n apple"; done; echo "Banana here"; clear -x 2> /dev/null; seq 400 480'
sleep 0.5
xdotool key shift+Prior
sleep 0.4
shot page
run 'echo clean > typed'
soon "shift and page up types nothing" says typed clean
xdotool key shift+Home
sleep 0.4
shot top
xdotool key shift+End ctrl+shift+f
sleep 0.4
xdotool type --delay 8 apple
sleep 0.5
shot newest
xdotool key Up Up
sleep 0.4
shot older
xdotool key ctrl+u
xdotool type --delay 8 nowhere-at-all
sleep 0.4
shot nothing
xdotool key Escape
sleep 0.3
shot closed
run 'echo back > after'
soon "esc gives the keyboard back" says after back
xdotool key ctrl+space
sleep 0.4
xdotool type --delay 8 'find in'
xdotool key Return
sleep 0.4
xdotool type --delay 8 'banana'
sleep 0.4
shot palette
shade() { magick "$pictures/$1.png" -fuzz 4% -fill white -opaque "$2" -fill black +opaque white -format '%[fx:int(mean*w*h)]' info:; }
differ() { [ "$(magick compare -metric AE "$pictures/$1.png" "$pictures/$2.png" null: 2>&1 | cut -d' ' -f1 | cut -d. -f1)" -gt 200 ]; }
soon "shift and home goes further than a page" differ page top
soon "the older match is somewhere else" differ newest older
soon "what is found is lit up" eval '[ "$(shade newest "#305068")" -gt 2000 ] && [ "$(shade newest "#736a44")" -gt 200 ] && [ "$(shade nothing "#305068")" = 0 ] && [ "$(shade closed "#305068")" = 0 ]'
xdotool key Escape
