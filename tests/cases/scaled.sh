way=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | head -1)
WAYLAND_DISPLAY=$way kscreen-doctor output.1.scale.1.5
sleep 1
echo 'sleep 1; stty size > size; [ -e sized ] || touch sized' >> .bash_profile
DISPLAY='' WAYLAND_DISPLAY=$way "$leshy" 2>> "$pictures/leshy.log" &
window=$!
soon "a window opens on a screen scaled to 150%" test -e sized
wide=$((ACROSS * 2 / 3 * 85 / 100)) tall=$((DOWN * 2 / 3 * 8 / 10))
magick -size "${ACROSS}x$DOWN" xc:magenta behind.png
display -window root behind.png
mkdir -p "$XDG_CONFIG_HOME/leshy"
echo 'return { opacity = 1 }' > "$XDG_CONFIG_HOME/leshy/init.lua"
shape() {
  python3 "$here/screen.py" "$pictures/scaled.png"
  magick "$pictures/scaled.png" -fill black -opaque magenta -fuzz 3% -trim -format '%w %h' info:
}
near() { read -r across down <<< "$(shape)"; [ $((across - wide)) -ge -3 ] && [ $((across - wide)) -le 3 ] && [ $((down - tall)) -ge -3 ] && [ $((down - tall)) -le 3 ]; }
soon "and still fills most of it, ${wide}x$tall" near
echo "it measured $(shape)"
kill "$window"
"$leshy" stop
