far=$PLACE/far
mkdir -p "$far/.local/bin" -m 700 "$far/run" .ssh bin
ln -s "$leshy" "$far/.local/bin/leshy"
printf 'Host far\n  HostName 10.0.0.1\nHost github.com\n  User git\n' > .ssh/config
cat > bin/ssh <<S
#!/bin/bash
echo "\$*" >> "$HOME/called"
[ ! -e "$HOME/broken" ] || { echo "ssh: connect to host far: No route to host" >&2; exit 255; }
case " \$* " in *" -O "*) exit 0;; esac
echo "Welcome to far" >&2
case "\${!#}" in *pipe) echo "Welcome to far";; esac
[[ "\${!#}" = *pipe ]] && echo \$\$ > "$HOME/ssh-pid"
export HOME=$far XDG_RUNTIME_DIR=$far/run
unset LESHY_SOCKET LESHY_SESSION
cd "$far"
exec bash -c "\${!#}"
S
printf '#!/bin/bash\necho "$@" >> %s/opened\n' "$HOME" > bin/xdg-open
chmod +x bin/ssh bin/xdg-open
export PATH=$HOME/bin:$PATH

open
xdotool key ctrl+space
sleep 0.5
xdotool type far
sleep 0.4
shot chosen
xdotool key Return
soon "a machine is reached over ssh" grep -q pipe called
sleep 2
run 'echo here > on-far'
soon "and typed into" says "$far/on-far" here
shot there
run 'leshy ssh -oProxyCommand=unwanted pi; echo asked > asked'
soon "that machine asks for ssh with options" says "$far/asked" asked
sleep 0.7
soon "and nothing is run here for it" eval '! grep -q unwanted called'
shot refused
touch broken
kill "$(cat ssh-pid)"
sleep 1
shot away
rm broken
sleep 3
run 'echo again > came-back'
soon "a lost connection comes back" says "$far/came-back" again
shot back
printf '# From far\n\nIt was copied.\n' > "$far/notes.md"
run 'clear; echo ~/notes.md; echo http://localhost:3999/x'
sleep 0.6
eval "$(xdotool getwindowgeometry --shell "$W")"
xdotool mousemove --window "$W" 60 8 click 1
sleep 1.5
shot document
xdotool key alt+w
sleep 0.4
xdotool mousemove --window "$W" 60 28 click 1
soon "a port on the other machine is brought here" grep -q -- '-O forward -L 127.0.0.1:3999:localhost:3999 far' called
soon "and the link opens through it" grep -q 'http://localhost:3999/x' opened
xdotool key ctrl+Tab
sleep 0.4
run 'echo near > near'
soon "ctrl+tab goes to the other machine" says near near
kill "$window"
"$leshy" stop
XDG_RUNTIME_DIR=$far/run HOME=$far "$leshy" stop

printf 'Host old\n' > .ssh/config
cat > bin/ssh <<S
#!/bin/bash
case "\${!#}" in *pipe) echo "bash: line 1: exec: leshy: not found" >&2; exit 127;; esac
echo "\$*" >> "$HOME/called"
exec bash --norc
S
open
xdotool key ctrl+space
sleep 0.4
xdotool type old
sleep 0.2
xdotool key Return
sleep 1.5
run 'echo plain > plain'
soon "a machine without leshy gets plain ssh" eval 'says plain plain && grep -qx old called'
shot plain
cat > bin/ssh <<S
#!/bin/bash
echo "\$*" >> "$HOME/called"
export HOME=$far
exec bash -c "\${!#}"
S
cat > bin/curl <<S
#!/bin/bash
[ ! -e "$HOME/offline" ] || exit 22
echo "\$*" > "$HOME/asked-for"
echo 'echo put there > "\$HOME/installed"'
S
chmod +x bin/curl
"$leshy" install -p 2222 old > installing 2>&1
echo $? > code
soon "leshy is put on another machine" eval 'says "$far/installed" "put there" && says code 0 && grep -q "leshy is on old" installing'
soon "by the public installer, over ssh" eval 'grep -q "/releases/latest/download/get.sh" asked-for && grep -q -- "-p 2222 old sh -c" called'
touch offline
"$leshy" install old > installing 2>&1
echo $? > code
soon "and a download that fails is said" eval '! says code 0 && grep -q "was not installed on old" installing'
kill "$window"
"$leshy" stop
