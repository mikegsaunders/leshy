mkdir -p bin .local/bin notes
printf '#!/bin/bash\necho "$@" >> %s/opened\n' "$HOME" > bin/xdg-open
chmod +x bin/xdg-open
export PATH=$HOME/bin:$PATH
ln -s "$FELICITTY" .local/bin/felicitty
{ echo '# A heading'; echo; echo 'Some **bold** words.'; seq -f '- item %g' 80; } > notes/plan.md
touch "$HOME/picture.png"
row() { xdotool mousemove --window "$W" 40 $((8 + 18 * $1)); }

open
run 'clear; echo https://example.org/a_b; echo notes/plan.md:3; echo $HOME/picture.png'
sleep 0.5
row 0; sleep 0.3; shot hovered; xdotool click 1
soon "a click opens a link in the browser" grep -qx 'https://example.org/a_b' opened
row 2; xdotool click 1
soon "and a picture in its own program" grep -qx "$HOME/picture.png" opened
row 1; xdotool click 1
sleep 1
shot reading
xdotool key Next
sleep 0.4
shot further
xdotool type 'x'
xdotool key alt+w
sleep 0.4
run 'echo still > here'
soon "alt+w closes a document and typing goes back" says here still

cat > sends.sh <<'S'
printf '\033]52;c;%s\007' "$(printf 'one\ntwo\n' | base64)"
printf '\033]8;;https://hidden.example/x\033\\a label\033]8;;\033\\\n'
S
run 'clear; bash sends.sh'
sleep 0.4
row 0; sleep 0.4; shot hidden
xdotool type 'cat > pasted'; xdotool key Return
xdotool key ctrl+shift+v
sleep 0.4
shot held
soon "a paste with line breaks waits" test ! -s pasted
xdotool key ctrl+shift+v
xdotool key ctrl+d
soon "until it is asked for again" says pasted "$(printf 'one\ntwo')"
xdotool key ctrl+Return
sleep 0.8
shot full
kill "$window"
