lady=$(getent passwd "$USER" | cut -d: -f6)/.local/share/ladybird
if [ ! -x "$lady/AppRun" ]; then
  echo "ok skipped, as Ladybird isn't installed"
  return
fi
far=$PLACE/far
mkdir -p "$far/.local/bin" -m 700 "$far/run" .ssh bin
ln -s "$leshy" "$far/.local/bin/leshy"
printf 'PS1="$ "\n' > "$far/.bash_profile"
printf 'Host far\n  HostName 10.0.0.1\n' > .ssh/config
cat > bin/ssh <<S
#!/bin/bash
echo "\$*" >> "$HOME/called"
case " \$* " in *" -O "*)
  while [ "\$1" != -L ]; do shift; done
  setsid python3 "$here/relay.py" "\$2" < /dev/null > /dev/null 2>&1 &
  sleep 0.3
  exit 0;; esac
export HOME=$far XDG_RUNTIME_DIR=$far/run PATH=$far/.local/bin:\$PATH
unset LESHY_SOCKET LESHY_SESSION
cd "$far"
exec bash -c "\${!#}"
S
printf '#!/bin/sh\nexec "%s/AppRun" "$@"\n' "$lady" > bin/ladybird
printf '#!/bin/bash\necho "$@" >> %s/opened\n' "$HOME" > bin/xdg-open
chmod +x bin/*
export PATH=$HOME/bin:$PATH
python3 "$here/site.py" "$PLACE/port" &
site=$!
soon "the site starts" test -s "$PLACE/port"
port=$(cat "$PLACE/port")
seen() { grep -qx "$1" "$PLACE/port.seen"; }
has() { grep -q -- "$2" "$far/$1"; }

open
xdotool key ctrl+space; sleep 0.4
xdotool type far; sleep 0.3
xdotool key Return
soon "a machine is reached" grep -q pipe called
sleep 1.5
run "leshy browse $port/framed"
sleep 2
shot asked
soon "nothing is loaded before a yes" test ! -e "$PLACE/port.seen"
xdotool key Return
soon "a yes brings the port here" grep -q -- "-O forward -L 127.0.0.1:[0-9]*:localhost:$port far" called
soon "by another number, as something here has that one" eval '! grep -q -- "-L 127.0.0.1:$port:" called'
soon "and loads the page" seen /framed
sleep 2
shot framed
soon "nothing private is asked for" test ! -e "$PLACE/port.private"
run "leshy browse --read > read 2>&1; leshy browse --shot --wide > wide 2>&1"
soon "the agent there reads it" has read 'The page itself'
soon "but can't load it wide" has wide 'only works on the computer'
cp "$far/read" "$pictures/read.txt"; cp "$far/wide" "$pictures/wide.txt"
xdotool key ctrl+alt+period ctrl+l
sleep 0.3
xdotool key --repeat 60 --delay 8 BackSpace
xdotool type "127.0.0.1:$port/next"
xdotool key Return
sleep 1.5
shot moved
xdotool key ctrl+alt+comma
sleep 0.3
run "leshy browse --read > moved 2>&1"
soon "and can't follow it to another site" has moved 'gone to another site'
private=$(grep -oP 'localhost:\K[0-9]+' <(curl -s "localhost:$port/framed"))
run "leshy browse http://2130706433:$private/"
sleep 2.5
xdotool key Return
sleep 2.5
shot secret
soon "an address that leads back here is refused" test ! -e "$PLACE/port.private"
kill "$window"
"$leshy" stop
XDG_RUNTIME_DIR=$far/run HOME=$far "$leshy" stop
kill "$site"
