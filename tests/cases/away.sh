far=$PLACE/far
mkdir -p "$far/.local/bin" -m 700 "$far/run" .ssh bin
ln -s "$leshy" "$far/.local/bin/leshy"
printf 'Host far\n  HostName 10.0.0.1\n' > .ssh/config
cat > bin/ssh <<S
#!/bin/bash
case " \$* " in *" -O "*) exit 0;; esac
echo "Welcome to far"
echo \$\$ >> "$HOME/ssh-pids"
export HOME=$far XDG_RUNTIME_DIR=$far/run
unset LESHY_SOCKET LESHY_SESSION
cd "$far"
exec bash -c "\${!#}"
S
chmod +x bin/ssh
export PATH=$HOME/bin:$PATH

open
run 'ssh() { leshy ssh "$@"; }; ssh far'
sleep 2.5
run 'KEPT=there; echo $HOME > at'
soon "leshy ssh opens a tab on the other machine's own server" says "$far/at" "$far"
shot far
while read one; do pkill -P "$one"; kill "$one"; done < ssh-pids 2> /dev/null
sleep 3
run 'echo $KEPT > still'
soon "a lost connection comes back to the same shell" says "$far/still" there
xdotool key alt+q
soon "the window hides" gone "$window"
soon "and the shell there carries on" eval 'HOME=$far XDG_RUNTIME_DIR=$far/run "$leshy" ls | grep -q hidden'
open
sleep 1.5
run 'echo $KEPT > returned'
soon "opening it again brings that tab back, in front" says "$far/returned" there
shot returned
xdotool key alt+q
soon "it hides again" gone "$window"
"$leshy" stop
open
sleep 1.5
run 'echo $KEPT > alone'
soon "and even when nothing here was left" says "$far/alone" there
xdotool key alt+q
soon "it hides once more" gone "$window"
HOME=$far XDG_RUNTIME_DIR=$far/run "$leshy" stop
rm -rf "$far/.local/state/leshy"
open
sleep 1.5
run 'echo $HOME > home'
soon "a tab that ended there gives way to a shell here" says home "$HOME"
shot ended
xdotool key alt+q
soon "it hides a last time" gone "$window"
soon "and is forgotten" grep -q '"tabs":\[\]' .local/state/leshy/elsewhere.json
"$leshy" stop
HOME=$far XDG_RUNTIME_DIR=$far/run "$leshy" stop
