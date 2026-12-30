desktop-file-validate "$here/../linux/leshy.desktop"; soon "its menu entry is sound" test $? = 0
echo 'sleep 1; stty size > size; [ -e sized ] || touch sized' >> .bash_profile
way=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | head -1)
DISPLAY='' WAYLAND_DISPLAY=$way "$leshy" 2>> "$pictures/leshy.log" &
window=$!
soon "a window opens on Wayland" test -e sized
read -r rows cols < size
wide=$((${ACROSS:-1412} * 85 / 100)) tall=$((${DOWN:-950} * 8 / 10))
soon "and its shell fills most of the screen (${cols}x$rows)" test $((cols * 9)) -gt $((wide - 30)) -a $((cols * 9)) -le "$wide" -a $((rows * 19)) -gt $((tall - 60)) -a $((rows * 19)) -le "$tall"
magick -size "${ACROSS}x$DOWN" xc:magenta behind.png
display -window root behind.png
look() { python3 "$here/screen.py" "$pictures/$1.png"; }
paper() { look "$1" && [ "$(magick "$pictures/$1.png" -fuzz 2% -fill white -opaque '#0a1e24' -fill black +opaque white -format '%[fx:int(mean*100)]' info:)" "$2" "$3" ]; }
shape() { magick "$pictures/$1.png" -fill black -opaque magenta -fuzz 3% -trim -format '%wx%h' info:; }
soon "what is behind shows through" paper through -lt 5
soon "and nothing is drawn around the window ($(shape through))" test "$(shape through)" = "${wide}x$tall"
mkdir -p "$XDG_CONFIG_HOME/leshy"
echo 'return { opacity = 1, decorations = true }' > "$XDG_CONFIG_HOME/leshy/init.lua"
soon "the settings make it solid" paper solid -gt 50
kill "$window"; wait "$window" 2> /dev/null
rm sized
DISPLAY='' WAYLAND_DISPLAY=$way WAYLAND_DEBUG=1 "$leshy" 2> named &
window=$!
sleep 2
soon "its window is matched to its menu entry" grep -q 'set_app_id("leshy")' named
soon "and bring back the title bar" eval 'look bordered && [ "$(shape bordered | cut -dx -f2)" -gt $((tall + 10)) ]'
kill "$window"
"$leshy" stop
