open
cat > emoji.sh <<'END'
printf '\033[2J\033[H'
printf 'plain 🚀 ✅ 🎉 text after\n'
printf '👩‍💻 👍🏽 🇬🇧 1️⃣ ❤️ done\n'
printf 'ab|\n🚀|\n'
printf '\033[1mbold 🔥\033[0m \033[2mfaint 🔥\033[0m \033[7mswapped 🔥\033[0m\n'
printf 'upright \033[3mslanted fjk\033[0m \033[1;3mboth fjk\033[0m\n'
printf '\033[8;1Hllllllllllllllllllll\033[9;1H\033[3mllllllllllllllllllll\033[0m\n'
END
run 'bash emoji.sh'
sleep 0.8
shot emoji
part() { magick "$pictures/emoji.png" -crop "$1" +repage "${@:2}" info:; }
soon "italics lean" eval '[ "$(part 180x19+4+133 -format "%#")" != "$(part 180x19+4+152 -format "%#")" ]'
if [ "$(fc-match -f '%{color}' emoji:color=true)" = True ]; then
  vivid() { [ "$(magick "$pictures/emoji.png" -crop "$1" +repage -fx '(u.r-u.g>0.35)||(u.b-u.r>0.35)' -format '%[fx:maxima]' info:)" = "$2" ]; }
  soon "emoji are in colour" vivid 18x19+58+0 1
  soon "and the text around them isn't" vivid 45x19+4+0 0
  soon "one takes two cells" eval '[ "$(part 9x19+22+38 -fuzz 10% -format "%@")" = "$(part 9x19+22+57 -fuzz 10% -format "%@")" ]'
  xdotool key ctrl+space
  sleep 1.5
  shot covered
else
  echo "no colour emoji font here, so emoji were not tried"
fi
