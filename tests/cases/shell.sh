open
run 'echo hello > typed'
soon "typing reaches the shell" says typed hello
run "clear; cat $here/look.txt"
sleep 0.6
shot look
cat > ruler.sh <<'END'
printf '\033[2J\033[H\033[31m'
printf 'M%.0s' $(seq 90)
printf '|\n\033[91G|\033[0m\n'
END
run 'bash ruler.sh'
sleep 0.6
shot ruler
edge() { magick "$pictures/ruler.png" -crop "1100x$1+0+$2" +repage -fuzz 10% -format '%@' info: | sed -E 's/^([0-9]+)x[0-9]+\+([0-9]+).*/\1 \2/' | awk '{print $1 + $2}'; }
soon "a long line ends exactly on its last cell" eval '[ "$(edge 14 2)" = "$(edge 14 20)" ]'
run 'stty size > before'
soon "the shell knows its size" test -s before
xdotool windowsize "$W" 900 500
sleep 0.6
run 'stty size > after'
soon "it hears about a new size" eval 'test -s after && ! cmp -s before after'
read -r rows cols < after
soon "its letters are their usual size (${cols}x$rows)" test "$cols" -ge 97 -a "$cols" -le 99 -a "$rows" -ge 24 -a "$rows" -le 26
shot smaller
run 'base64 -w 76 /dev/urandom | head -c 20000000 > big; touch made'
soon "a big file is ready" test -e made
run 'for i in 1 2 3; do s=$(date +%s%N); cat big; e=$(date +%s%N); echo $(((e - s) / 1000000)) >> took; sleep 0.3; done; touch end'
soon "twenty megabytes go by three times" test -e end
echo "ok printing took $(tr '\n' ' ' < took)ms"
run "clear; seq 1500000; printf '\\033[48;2;200;0;200m%2000s\\033[0m\\n'; seq 5"
sleep 1
purple() { [ "$(magick "$W.png" -fuzz 3% -fill white -opaque '#c800c8' -fill black +opaque white -format '%[fx:int(mean*100)]' info:)" -ge 10 ]; }
soon "the end of a flood is shown" eval 'import -window "$W" "$W.png" && purple'
xdotool mousemove --window "$W" 400 200 click --repeat 40 --delay 10 4
sleep 0.5
soon "and the lines before it are kept" eval 'import -window "$W" "$W.png" && ! purple'
shot flood
xdotool click --repeat 60 --delay 10 5
run 'clear'
sleep 1
ticks() { awk '{print $14 + $15}' "/proc/$window/stat"; }
from=$(ticks); sleep 4; echo "ok idle uses $(( ($(ticks) - from) / 4 ))% of a core, $(awk '/VmRSS/{print int($2/1024)}' "/proc/$window/status") MB"
covers() { shot paper; [ "$(magick "$pictures/paper.png" -fuzz 2% -fill white -opaque "$1" -fill black +opaque white -format '%[fx:int(mean*100)]' info:)" -ge "$2" ]; }
soon "the window is its own colour" covers '#0a1e24' 90
run "clear; printf '\\033]11;#304050\\007'"
soon "a program can change it" covers '#304050' 85
run "clear; printf '\\033]111\\007'"
soon "and change it back" covers '#0a1e24' 90
run "clear; printf '\\033[?5h'"
soon "or swap ink and paper" covers '#ecf0c1' 85
run "clear; printf '\\033[?5l'"
soon "and back" covers '#0a1e24' 90
run 'exit'
soon "exit closes the window" gone "$window"
