lady=$(getent passwd "$USER" | cut -d: -f6)/.local/share/ladybird
if [ ! -x "$lady/AppRun" ]; then
  echo "ok skipped, as Ladybird isn't installed"
  return
fi
mkdir -p bin
printf '#!/bin/sh\nexec "%s/AppRun" "$@"\n' "$lady" > bin/ladybird
chmod +x bin/ladybird
ln -s "$leshy" bin/leshy
export PATH=$HOME/bin:$PATH
python3 "$here/site.py" "$PLACE/port" &
site=$!
soon "the site starts" test -s "$PLACE/port"
port=$(cat "$PLACE/port")
has() { grep -q -- "$2" "$1"; }

open
run "leshy browse --read > none 2>&1; leshy browse $port; leshy browse --read > read 2>&1; echo \$? > code"
soon "nothing is open yet" has none 'no page is open'
soon "the agent reads the page" has read 'nothing sent'
soon "and hears of no problems" has read 'no problems'
soon "and that it worked" says code 0
run "leshy browse --type Ada --into 'Full name' > typed 2>&1; leshy browse --click 'Send it' > sent 2>&1; leshy browse --read > read2 2>&1"
soon "it fills in a field" has typed 'which now reads “Ada”'
soon "and presses a button" has read2 'sent Ada'
shot filled
run "leshy browse --shot seen.png > saved 2>&1; leshy browse --click Nothing > wrong 2>&1; leshy browse --press ctrl+l > keys 2>&1"
soon "it saves a picture" eval 'file seen.png | grep -q "PNG image data"'
cp seen.png "$pictures/seen.png"
soon "it is told what isn't there" has wrong 'nothing on the page is called'
soon "and which keys there are" has keys 'the keys are enter'
run "leshy browse --click 'Next page' > next 2>&1; leshy browse --reload > reload 2>&1; leshy browse --shot --wide wide.png > /dev/null 2>&1"
soon "it follows a link" has next '/next'
soon "and loads it again" has reload 'reloaded'
soon "and sees it wide" eval 'file wide.png | grep -q "1280 x"'
kill "$window"
sleep 1
open
run "leshy browse --read > back 2>&1"
soon "the page comes back where it was" has back 'The next page'
shot back; cp back "$pictures/back.txt"
run "leshy browse --close > closed 2>&1; leshy browse --read > after 2>&1"
soon "the agent closes it" has closed closed
soon "and it is gone" has after 'no page is open'
kill "$window"
sleep 0.5
open
sleep 1
run "leshy browse --read > still 2>&1"
soon "and it stays closed" has still 'no page is open'
kill "$window"
"$leshy" stop
kill "$site"
