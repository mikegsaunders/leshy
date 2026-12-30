#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

graphics=/usr/local/lib/libwgpu_native.so
graphics_licences=https://raw.githubusercontent.com/gfx-rs/wgpu-native/v29.0.1.1
blood=$HOME/.blood/toolchains/v$(sed -n 's/^ *toolchain: "\(.*\)"$/\1/p' package.blood)
version=$(sed -n 's/^ *version: "\(.*\)"$/\1/p' package.blood)
[ -z "$(git status --porcelain)" ] || { echo "commit first: a release is built from what is committed" >&2; exit 1; }
echo "be0d8270dd9d78e1039eeb413ee21be8a89776a752e56d6b0f57eefbbc2d749c  $graphics" | sha256sum -c --quiet

BLOOD_CPU=x86-64-v3 ./build.sh
[ "$(target/leshy --version)" = "leshy $version" ] || { echo "leshy --version and package.blood disagree" >&2; exit 1; }

out=target/release
rm -rf "$out"
mkdir -p "$out/leshy/bin" "$out/leshy/lib/leshy" "$out/leshy/licences" "$out/leshy/share"
install -m 755 target/leshy "$out/leshy/bin/leshy"
install -m 755 "$graphics" "$out/leshy/lib/leshy/libwgpu_native.so"
install -m 644 linux/menu.sh linux/leshy.desktop logo.svg "$out/leshy/share/"
install -m 644 skills/leshy/SKILL.md README.md LICENSE "$out/leshy/"
for file in LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt; do
  install -m 644 "$blood/$file" "$out/leshy/licences/blood-$file"
done
for file in LICENSE.MIT LICENSE.APACHE; do
  curl -fsSL -o "$out/leshy/licences/wgpu-native-$file" "$graphics_licences/$file"
done
tar -C "$out" --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$(git log -1 --format=%ct)" -cf - leshy |
  gzip -9n > "$out/leshy-linux-x86_64.tar.gz"
(cd "$out" && sha256sum leshy-linux-x86_64.tar.gz > leshy-linux-x86_64.tar.gz.sha256)
cp get.sh "$out/get.sh"
echo "made leshy $version from $(git describe --always) in $out"
