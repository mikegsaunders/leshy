way=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | head -1)
clang -o hand "$here/hand.c" -lwayland-client || echo "not ok the hand is built"
hand() { WAYLAND_DISPLAY=$way ./hand "$@"; }
chord() { hand +29 +56 "+$1" "-$1" -56 -29; }
cat > where.js << 'S'
const one = workspace.windowList().find((one) => String(one.resourceClass) === "leshy");
const at = one ? one.frameGeometry : { x: 0, y: 0, width: 0, height: 0 };
callDBus("org.leshy.Test", "/", "org.leshy.Test", "Told", [at.x, at.y, at.width, at.height].map(Math.round).join(" "));
S
where() { python3 "$here/where.py" "$PWD/where.js"; }
is_at() { at=$(where); [ "$at" = "$1" ]; }
echo 'touch opened' >> .bash_profile
DISPLAY='' WAYLAND_DISPLAY=$way "$leshy" 2>> "$pictures/leshy.log" &
window=$!
soon "a window opens" test -e opened
sleep 1
wide=$((ACROSS * 85 / 100)) tall=$((DOWN * 8 / 10)) small=$((ACROSS * 6 / 10))
top=$(((DOWN - tall) / 2))
chord 103
soon "ctrl+alt+up centres it" is_at "$(((ACROSS - small) / 2)) $top $small $tall"
echo "it is at $(where)"
chord 108
soon "ctrl+alt+down centres it wider" is_at "$(((ACROSS - wide) / 2)) $top $wide $tall"
chord 106
soon "ctrl+alt+right moves it to the next screen" is_at "$((ACROSS + (ACROSS - wide) / 2)) $top $wide $tall"
echo "it is at $(where)"
chord 106
soon "and round to the first again" is_at "$(((ACROSS - wide) / 2)) $top $wide $tall"
chord 105
soon "ctrl+alt+left goes the other way" is_at "$((ACROSS + (ACROSS - wide) / 2)) $top $wide $tall"
chord 105
soon "and back" is_at "$(((ACROSS - wide) / 2)) $top $wide $tall"
middle=$((ACROSS / 2)) half=$((DOWN / 2))
hand "@$middle,$half" +125 +b272 "@$((middle + 40)),$((half + 20))" "@$((middle + 60)),$((half + 30))" -b272 -125
soon "meta and the left button move it" is_at "$(((ACROSS - wide) / 2 + 60)) $((top + 30)) $wide $tall"
echo "it is at $(where)"
hand "@$((middle + 700)),$((half + 400))" +125 +b273 "@$((middle + 680)),$((half + 390))" "@$((middle + 650)),$((half + 370))" -b273 -125
soon "meta and the right button resize it" is_at "$(((ACROSS - wide) / 2 + 60)) $((top + 30)) $((wide - 50)) $((tall - 30))"
echo "it is at $(where)"
soon "and nothing is left behind" eval '! ls "$XDG_RUNTIME_DIR"/leshy/*.js'
kill "$window"
"$leshy" stop
