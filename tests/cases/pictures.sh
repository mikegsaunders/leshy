magick -size 300x200 xc:'#ff0000' red.png
magick -size 300x200 xc:'#00ff00' green.jpg
magick -size 4000x1000 xc:'#0000ff' wide.png
magick -size 300x200 xc:'#ff00ff' side.png
magick -size 300x200 xc:'#ffff00' yellow.gif
echo no > not.png
mkdir bare; for each in bash cat clear grep mv sh; do ln -s "$(command -v $each)" bare/; done; ln -s "$leshy" bare/leshy
colour() { shot look; [ "$(magick "$pictures/look.png" -fuzz 12% -fill black +opaque "$1" -fill white -opaque "$1" -format '%[fx:int(mean*w*h)]' info:)" -gt "$2" ]; }
none() { ! colour "$1" 100; }

open
run 'leshy show red.png; leshy show green.jpg'
soon "a picture is shown at its own size" colour '#ff0000' 55000
soon "and a jpeg" colour '#00ff00' 55000
shot shown
run 'leshy show not.png 2> why; leshy show missing.png 2>> why'
soon "what isn't a picture is refused" grep -q 'not a picture' why
soon "and what isn't there" grep -q 'could not open' why
kill "$window"; wait "$window" 2> /dev/null
open
soon "pictures are still there after reopening" eval "colour '#ff0000' 55000 && colour '#00ff00' 55000"
shot reopened
run 'clear; leshy show red.png; seq 60'
soon "a picture scrolls off the top" none '#ff0000'
kill "$window"; wait "$window" 2> /dev/null
open
xdotool mousemove 400 300
xdotool click --repeat 64 --delay 15 4
soon "and is still in the history after reopening" colour '#ff0000' 55000
shot history
run 'clear; PATH=$PWD/bare leshy show yellow.gif'
soon "a gif is shown without ImageMagick" colour '#ffff00' 55000
run 'clear; PATH=$PWD/bare leshy show wide.png; echo under > under'
soon "a wide picture fills the width" colour '#0000ff' 330000
soon "and typing goes on under it" says under under
shot wide
run 'clear'
soon "clearing takes it away" none '#0000ff'
run 'leshy show side.png --beside'
soon "a picture opens beside" colour '#ff00ff' 55000
shot beside
magick -size 300x200 xc:'#00ffff' new.png && mv new.png side.png
soon "and changes when the file does" eval "colour '#00ffff' 55000 && none '#ff00ff'"
kill "$window"; wait "$window" 2> /dev/null
open
soon "it is still beside after reopening" colour '#00ffff' 55000
kill "$window"
"$leshy" stop
