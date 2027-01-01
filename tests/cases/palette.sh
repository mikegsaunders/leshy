open
xdotool key ctrl+space
sleep 0.9
shot open
xdotool type left
sleep 0.3
shot typed
xdotool key Return
sleep 0.3
xdotool key ctrl+bracketright
sleep 0.7
shot left
run 'echo two > two'
soon "a second shell of our own is typed into" says two two
xdotool key alt+comma
sleep 0.3
run 'stty size > beside'
soon "the tabs take room at the left" eval 'test -s beside'
xdotool key alt+w
sleep 0.5
run 'exit'
soon "the last tab closes the window" gone "$window"
soon "the place for tabs is remembered" grep -q '"tabs":"left"' .local/state/leshy/choices.json
mkdir -p "$XDG_CONFIG_HOME/leshy"
echo 'return { font_size = 24, colour = 1 }' > "$XDG_CONFIG_HOME/leshy/init.lua"
open
shot mistake
echo 'return { font_size = 24, keys = { ["ctrl+g"] = function(pane) return { type = "echo " .. tostring(pane.remote) .. " > told\r" } end } }' > "$XDG_CONFIG_HOME/leshy/init.lua"
sleep 1.5
shot large
xdotool key ctrl+g
soon "a key runs a function from init.lua" says told false
echo 'return { ["ctrl+g"] = { type = "echo split > split\r" } }' > "$XDG_CONFIG_HOME/leshy/mine.lua"
echo 'return { keys = require("mine") }' > "$XDG_CONFIG_HOME/leshy/init.lua"
sleep 1.5
xdotool key ctrl+g
soon "and a key from a file beside it" says split split
echo 'return { ["ctrl+g"] = { type = "echo changed > split\r" } }' > "$XDG_CONFIG_HOME/leshy/mine.lua"
sleep 1.5
xdotool key ctrl+g
soon "which applies when it is saved too" says split changed
kill "$window"
