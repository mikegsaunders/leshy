way=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | head -1)
clang -o hand "$here/hand.c" -lwayland-client || echo "not ok the hand is built"
hand() { WAYLAND_DISPLAY=$way ./hand "$@"; }
printf 'callDBus("org.leshy.Test", "/", "org.leshy.Test", "Told", (() => { const one = workspace.windowList().find((one) => String(one.resourceClass) === "leshy"); return one ? [one.frameGeometry.x, one.frameGeometry.y].map(Math.round).join(" ") : ""; })());' > where.js
printf 'const one = workspace.windowList().find((one) => one.caption === "peer"); if (one) { one.keepAbove = true; one.frameGeometry = { x: 0, y: 0, width: 120, height: 120 }; } callDBus("org.leshy.Test", "/", "org.leshy.Test", "Told", one ? "moved" : "no");' > peer.js
cat >> .bash_profile <<'S'
clear
echo chosenword
for n in 1 2 3; do read -r line; echo "$line" > line$n; done
sleep 2
printf '\a'
S
DISPLAY='' WAYLAND_DISPLAY=$way "$leshy" 2>> "$pictures/leshy.log" &
window=$!
sleep 2.5
read -r left top < <(python3 "$here/where.py" "$PWD/where.js")
DISPLAY='' WAYLAND_DISPLAY=$way GDK_BACKEND=wayland python3 "$here/peer.py" "file://$PWD/my%20notes.md" 2> peer.log &
peer=$!
soon "another program opens" grep -q ready told
soon "and is put in the corner" eval '[ "$(python3 "$here/where.py" "$PWD/peer.js")" = moved ]'
word="@$((left + 40)),$((top + 10))" empty="@$((left + 600)),$((top + 400))" outside="@60,60"
hand "$empty" +b272 -b272
sleep 0.5
hand "$word" +b272 -b272 +b272 -b272
sleep 0.3
hand "$empty" +b274 -b274 +28 -28
soon "a middle click pastes what is selected" says line1 chosenword
hand "$outside" +b272 -b272
soon "and so do other programs" grep -q 'chosen chosenword' told
sleep 0.3
hand "$empty" +b274 -b274 +28 -28
soon "what another program selects is pasted too" says line2 "from elsewhere"
hand "$outside" +b272 "@80,80" "@$((left + 300)),$((top + 300))" "@$((left + 320)),$((top + 320))" "$empty" -b272
sleep 0.5
python3 "$here/screen.py" "$pictures/dropped.png"
hand +b272 -b272 +28 -28
soon "a dropped file types its path, as one word" says line3 "'$PWD/my notes.md'"
hand "$outside" +b272 -b272
soon "a bell behind another window sends a notification" grep -q '^notice 0 .*: tab waiting$' told
soon "and the taskbar button lights up" eval 'grep "^badge" told | tail -1 | grep -qx "badge application://leshy.desktop True"'
hand "$empty" +b272 -b272
soon "until leshy is looked at" eval 'grep "^badge" told | tail -1 | grep -qx "badge application://leshy.desktop False"'
soon "which goes once leshy is looked at" grep -q 'closed 7' told
cat told peer.log
kill "$peer" "$window"
"$leshy" stop
