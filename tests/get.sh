#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
work=target/get
rm -rf "$work"
mkdir -p "$work/bad"
cp target/release/leshy-linux-x86_64.tar.gz* "$work/bad/"
printf x >> "$work/bad/leshy-linux-x86_64.tar.gz"

cat > "$work/inside.sh" <<'I'
check() { if eval "$2"; then echo "ok $1"; else echo "not ok $1"; fi; }
get() { sh /release/get.sh > /tmp/said 2>&1; }
export LESHY_FROM=file:///release
bin=$HOME/.local/bin/leshy
if command -v apt-get > /dev/null; then { apt-get -qq update; apt-get -qq install -y curl; } > /dev/null 2>&1; fi
if [ "$1" = old ]; then
  get; check "an old system is refused" '[ $? = 1 ] && grep -q "glibc 2.38" /tmp/said && [ ! -e $bin ]'
  exit
fi
get; check "missing libraries are named" '[ $? = 1 ] && grep -q "libwayland-client.so.0" /tmp/said && [ ! -e $bin ]'
line=$(sed -n 's/^  sudo //p' /tmp/said)
$line -y > /tmp/packages 2>&1; check "the packages it names exist" '[ $? = 0 ]'
LESHY_FROM=file:///bad get; check "a changed download is refused" '[ $? = 1 ] && grep -q checksum /tmp/said && [ ! -e $bin ]'
mkdir -p $HOME/.claude
get; check "it installs" '[ $? = 0 ] && $bin --version | grep -q "^leshy [0-9]"'
check "it uses the library it came with" 'ldd $bin | grep -q "$HOME/.local/lib/leshy/libwgpu_native.so\|local/bin/../lib/leshy/libwgpu_native.so"'
check "it adds the skill" '[ -s $HOME/.claude/skills/leshy/SKILL.md ]'
entry=$HOME/.local/share/applications/leshy.desktop
check "it is in the app menu" 'grep -qx "Exec=\"$bin\"" $entry && grep -qx "Exec=\"$bin\" new" $entry && grep -qx "TryExec=$bin" $entry'
check "with its icon" 'grep -q "<svg" $HOME/.local/share/icons/hicolor/scalable/apps/leshy.svg'
check "it says the folder is not on the PATH" 'grep -q "not on your PATH" /tmp/said'
get; check "it installs again" '[ $? = 0 ] && $bin --version > /dev/null'
check "it leaves nothing behind" '[ -z "$(find $HOME/.local -name "*.new")$(ls -d /tmp/tmp.* 2> /dev/null)" ]'
I

try() {
  timeout 200 podman run --rm --security-opt label=disable -v "$PWD/target/release:/release:ro" -v "$PWD/$work/bad:/bad:ro" \
    -v "$PWD/$work/inside.sh:/inside.sh:ro" "$1" bash /inside.sh "$2" > "$work/$3.log" 2>&1
}
try registry.fedoraproject.org/fedora:44 new fedora &
try docker.io/library/ubuntu:24.04 new ubuntu &
try docker.io/library/debian:13 new debian &
try docker.io/library/debian:12 old older &
wait
for system in fedora ubuntu debian older; do sed -n "s/^\(not \)\?ok /&$system: /p" "$work/$system.log"; done | tee "$work/all"
[ "$(grep -c '^ok' "$work/all")" = 34 ] && ! grep -q '^not ok' "$work/all"
