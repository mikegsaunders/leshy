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
case " \$* " in *" -s "*) [ -e "$HOME/slow" ] && exec python3 "$HOME/slowly"; for one in /usr/libexec/openssh/sftp-server /usr/lib/openssh/sftp-server /usr/lib/ssh/sftp-server; do [ -x \$one ] && exec \$one; done;; esac
echo "Welcome to far"
exec bash -c "\${!#}"
S
chmod +x bin/ssh
cat > slowly <<'S'
import glob, os, subprocess, sys, time
server = next(p for p in ("/usr/libexec/openssh/sftp-server", "/usr/lib/openssh/sftp-server", "/usr/lib/ssh/sftp-server") if os.path.exists(p))
child = subprocess.Popen([server], stdin=subprocess.PIPE)
while some := os.read(0, 65536):
    child.stdin.write(some)
    child.stdin.flush()
    if os.path.exists(os.path.dirname(os.path.abspath(__file__)) + "/slow"):
        time.sleep(0.02)
child.stdin.close()
child.wait()
S
head -c 60000000 /dev/zero > plans/big.bin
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
sleep 0.3
shot sent
soon "and its session ends by itself" sessions 1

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
soon "and that ends by itself too" sessions 1
echo new > "$far/papers/letter.txt"
run 'leshy fetch far:papers/letter.txt'
sleep 1
shot asks
soon "nothing is replaced without asking" says letter.txt old
run y
soon "and is once agreed" says letter.txt new
soon "nothing is left behind" eval '! ls -d .leshy-fetch-*'

echo newest > "$far/papers/letter.txt"
get_letter() {
  xdotool key ctrl+space
  choose "fetch a file"
  choose far
  sleep 1
  choose papers
  sleep 1
  xdotool type letter
  sleep 0.3
  xdotool key Return
}
get_letter
sleep 2.5
shot question
soon "a question waits in a box" says letter.txt new
xdotool key Escape
sleep 0.5
shot waiting
soon "and can be put away" sessions 2
W_WIDE=$(xdotool getwindowgeometry --shell "$W" | sed -n 's/^WIDTH=//p')
W_TALL=$(xdotool getwindowgeometry --shell "$W" | sed -n 's/^HEIGHT=//p')
press_line() { xdotool mousemove --window "$W" $((W_WIDE - 40)) $((W_TALL - 10)) click 1; }
press_line
sleep 1
xdotool type y
xdotool key Return
soon "and is answered once its line is clicked" says letter.txt newest
soon "and then it is over" sessions 1

touch slow
xdotool key ctrl+space
choose "send a file"
sleep 0.4
choose plans
sleep 0.4
xdotool type big
sleep 0.3
xdotool key Return
sleep 0.4
choose far
sleep 3
shot progress
run 'echo typed > typed'
soon "the shell is free while a file goes" says typed typed
soon "which is still going" sessions 2
press_line
sleep 1
shot opened
xdotool key Escape
sleep 0.5
kill "$window"
soon "the window closes" gone "$window"
soon "and the file still goes" sessions 2
open
sleep 1
shot again
run 'echo more > typed'
soon "a new window opens on the shell" says typed more
press_line
sleep 1
xdotool key ctrl+c
sleep 0.3
shot stopped
soon "Ctrl+C in its box stops it" sessions 1
rm slow
echo last > "$far/papers/letter.txt"
get_letter
sleep 2.5
xdotool key ctrl+c
soon "and stops one that is asking" sessions 1
soon "without replacing anything" says letter.txt newest
kill "$window"
"$leshy" stop
