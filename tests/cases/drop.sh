way=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | head -1)
clang -o hand "$here/hand.c" -lwayland-client || echo "not ok the hand is built"
hand() { WAYLAND_DISPLAY=$way ./hand "$@"; }
printf 'callDBus("org.leshy.Test", "/", "org.leshy.Test", "Told", (() => { const one = workspace.windowList().find((one) => String(one.resourceClass) === "leshy"); return one ? [one.frameGeometry.x, one.frameGeometry.y].map(Math.round).join(" ") : ""; })());' > where.js
printf 'const one = workspace.windowList().find((one) => one.caption === "peer"); if (one) { one.keepAbove = true; one.frameGeometry = { x: 0, y: 0, width: 120, height: 120 }; } callDBus("org.leshy.Test", "/", "org.leshy.Test", "Told", one ? "moved" : "no");' > peer.js
far=$PLACE/far
mkdir -p "$far/.local/bin" -m 700 "$far/run" .ssh bin
ln -s "$leshy" "$far/.local/bin/leshy"
printf 'Host far\n  HostName 10.0.0.1\n' > .ssh/config
echo notes > "my notes.md"
cat > bin/ssh <<S
#!/bin/bash
export HOME=$far XDG_RUNTIME_DIR=$far/run
unset LESHY_SOCKET LESHY_SESSION
cd "$far"
case " \$* " in
  *" -O "*) exit 0;;
  *" -s "*) for one in /usr/libexec/openssh/sftp-server /usr/lib/openssh/sftp-server /usr/lib/ssh/sftp-server; do [ -x \$one ] && exec \$one; done;;
esac
exec bash -c "\${!#}"
S
chmod +x bin/ssh
echo "'$leshy' ssh far" >> .bash_profile
export PATH=$HOME/bin:$PATH
changed() { magick compare -metric AE "$pictures/before.png" "$pictures/after.png" null: 2>&1 | awk '{ print ($1 > 20000) ? "yes" : "no" }'; }

DISPLAY='' WAYLAND_DISPLAY=$way "$leshy" 2>> "$pictures/leshy.log" &
window=$!
sleep 3
read -r left top < <(python3 "$here/where.py" "$PWD/where.js")
DISPLAY='' WAYLAND_DISPLAY=$way GDK_BACKEND=wayland python3 "$here/peer.py" "file://$PWD/my%20notes.md" 2> peer.log &
peer=$!
soon "another program opens" grep -q ready told
soon "and is put in the corner" eval '[ "$(python3 "$here/where.py" "$PWD/peer.js")" = moved ]'
empty="@$((left + 600)),$((top + 400))"
hand "$empty" +b272 -b272
sleep 1
python3 "$here/screen.py" "$pictures/before.png"
hand "@60,60" +b272 "@80,80" "@$((left + 300)),$((top + 300))" "@$((left + 320)),$((top + 320))" "$empty" -b272
sleep 1
python3 "$here/screen.py" "$pictures/after.png"
soon "a file dropped on another machine's tab asks where to send it, at once" eval '[ "$(changed)" = yes ]'
hand "$empty" +28 -28
soon "and is sent there" says "$far/my notes.md" notes
cat peer.log
kill "$peer" "$window"
HOME=$far XDG_RUNTIME_DIR=$far/run "$leshy" stop
"$leshy" stop
