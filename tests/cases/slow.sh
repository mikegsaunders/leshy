mkdir -p .ssh bin
printf 'Host slow\n' > .ssh/config
printf '#!/bin/bash\nexec sleep 60\n' > bin/ssh
chmod +x bin/ssh
export PATH=$HOME/bin:$PATH

near() { [ $((WIDTH - $1)) -ge -1 ] && [ $((WIDTH - $1)) -le 1 ] && [ $((HEIGHT - $2)) -ge -1 ] && [ $((HEIGHT - $2)) -le 1 ]; }

open
eval "$(xdotool getwindowgeometry --shell "$W")"
soon "it opens at most of the screen (${WIDTH}x$HEIGHT)" near $((${ACROSS:-1412} * 85 / 100)) $((${DOWN:-950} * 8 / 10))
run true
xdotool key ctrl+space
sleep 0.4
xdotool type slow
sleep 0.4
xdotool key Return
sleep 2
shot connecting
xdotool key ctrl+Tab
sleep 0.3
xdotool key alt+w
sleep 0.5
shot last
xdotool key alt+w
soon "the last tab closes while its machine is still being reached" gone "$window"
"$leshy" stop
