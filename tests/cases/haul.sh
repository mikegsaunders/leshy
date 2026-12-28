far=$PLACE/far
mkdir -p "$far/papers" .ssh bin plans
printf 'Host far\n  HostName 10.0.0.1\nHost near\n' > .ssh/config
echo plan > "plans/the plan.txt"
echo old > "$far/papers/letter.txt"
cat > bin/ssh <<S
#!/bin/bash
echo "\$*" >> "$HOME/called"
export HOME=$far
cd "$far"
case " \$* " in *" -s "*) for one in /usr/libexec/openssh/sftp-server /usr/lib/openssh/sftp-server /usr/lib/ssh/sftp-server; do [ -x \$one ] && exec \$one; done;; esac
echo "Welcome to far"
exec bash -c "\${!#}"
S
chmod +x bin/ssh
export PATH=$HOME/bin:$PATH
choose() { sleep 0.4; xdotool type --delay 8 -- "$1"; sleep 0.3; xdotool key Return; }

open
xdotool key ctrl+space
choose "send a file"
sleep 0.4
shot files
choose plans
sleep 0.4
xdotool type "the plan"
sleep 0.3
xdotool key Return
sleep 0.4
shot machines
choose far
soon "a file chosen in the palette is sent" says "$far/the plan.txt" plan
sleep 0.6
shot sent
soon "in a tab of its own" sessions 2
xdotool key Return
soon "which Enter closes" sessions 1

xdotool key ctrl+space
choose "fetch a file"
choose far
sleep 1
shot there
choose papers
sleep 1
xdotool type letter
sleep 0.3
xdotool key Return
soon "a file on another machine is fetched" says letter.txt old
xdotool key Return
soon "and its tab closes" sessions 1
echo new > "$far/papers/letter.txt"
run 'leshy fetch far:papers/letter.txt'
sleep 1
shot asks
soon "nothing is replaced without asking" says letter.txt old
run y
soon "and is once agreed" says letter.txt new
soon "nothing is left behind" eval '! ls -d .leshy-fetch-*'
kill "$window"
"$leshy" stop
