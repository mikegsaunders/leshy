#!/bin/sh
set -eu
program=$1
logo=$2
entry=$(dirname "$0")/leshy.desktop
data=${XDG_DATA_HOME:-$HOME/.local/share}
icons=$data/icons/hicolor/scalable/apps

mkdir -p "$data/applications" "$icons"
cp "$logo" "$icons/leshy.svg"
awk -v program="$program" '
  /^TryExec=/ { print "TryExec=" program; next }
  /^Exec=/ { sub(/^Exec=leshy/, ""); print "Exec=\"" program "\"" $0; next }
  { print }
' "$entry" > "$data/applications/.leshy.new"
mv -f "$data/applications/.leshy.new" "$data/applications/leshy.desktop"
echo "added leshy to the app menu"
