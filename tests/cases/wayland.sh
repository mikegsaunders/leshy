echo 'sleep 1; stty size > size; [ -e sized ] || touch sized' >> .bash_profile
way=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | head -1)
DISPLAY='' WAYLAND_DISPLAY=$way "$leshy" 2>> "$pictures/leshy.log" &
window=$!
soon "a window opens on Wayland" test -e sized
read -r rows cols < size
wide=$((${ACROSS:-1412} * 85 / 100)) tall=$((${DOWN:-950} * 8 / 10))
soon "and its shell fills most of the screen (${cols}x$rows)" test $((cols * 9)) -gt $((wide - 30)) -a $((cols * 9)) -le "$wide" -a $((rows * 19)) -gt $((tall - 60)) -a $((rows * 19)) -le "$tall"
kill "$window"
"$leshy" stop
