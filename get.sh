#!/bin/sh
set -eu

stop() {
  echo "leshy: $*" >&2
  exit 1
}

packages() {
  if command -v dnf > /dev/null; then
    echo "sudo dnf install libwayland-client libxkbcommon libxcb harfbuzz fontconfig freetype vulkan-loader mesa-vulkan-drivers"
  elif command -v apt-get > /dev/null; then
    echo "sudo apt-get install libwayland-client0 libxkbcommon0 libxcb1 libxcb-randr0 libharfbuzz0b libfontconfig1 libfreetype6 libvulkan1 mesa-vulkan-drivers"
  elif command -v pacman > /dev/null; then
    echo "sudo pacman -S wayland libxkbcommon libxcb harfbuzz fontconfig freetype2 vulkan-icd-loader"
  else
    echo "install them with your package manager"
  fi
}

get_leshy() {
  from=${LESHY_FROM:-https://github.com/mikegsaunders/leshy/releases/latest/download}
  name=leshy-linux-x86_64.tar.gz

  [ "$(uname -s)" = Linux ] || stop "this download is for Linux. The README says how to build it for Windows."
  [ "$(uname -m)" = x86_64 ] || stop "this download is for 64-bit Intel and AMD processors. The README says how to build it."
  for flag in avx2 bmi2 fma movbe; do
    grep -qw "$flag" /proc/cpuinfo || stop "this processor is too old for this download, as it has no $flag. The README says how to build it."
  done
  for tool in curl tar gzip sha256sum ldd; do
    command -v "$tool" > /dev/null || stop "$tool is needed to install it"
  done

  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  trap 'exit 1' HUP INT TERM
  curl -fsSL --proto-redir '=https' -o "$work/$name" "$from/$name" || stop "could not download $from/$name"
  curl -fsSL --proto-redir '=https' -o "$work/$name.sha256" "$from/$name.sha256" || stop "could not download its checksum"
  (cd "$work" && sha256sum -c "$name.sha256" > /dev/null 2>&1) || stop "the download does not match its checksum, so nothing was installed"
  tar -xzf "$work/$name" -C "$work" --no-same-owner
  new=$work/leshy

  needs=$(ldd "$new/bin/leshy" 2>&1 || true)
  case $needs in
    *GLIBC_*"not found"*) stop "this system's C library is too old for this download, which needs glibc 2.38. The README says how to build it." ;;
  esac
  missing=$(echo "$needs" | sed -n 's/^[[:space:]]*\(.*\) => not found.*/  \1/p')
  if [ -n "$missing" ]; then
    echo "leshy needs these libraries first, so nothing was installed:" >&2
    echo "$missing" >&2
    echo "To get them, then run this again:" >&2
    echo "  $(packages)" >&2
    exit 1
  fi
  version=$("$new/bin/leshy" --version) || stop "the download does not run here, so nothing was installed"

  bin=$HOME/.local/bin
  lib=$HOME/.local/lib/leshy
  mkdir -p "$bin" "$lib"
  for file in "$new"/lib/leshy/*; do
    cp "$file" "$lib/.new"
    mv -f "$lib/.new" "$lib/${file##*/}"
  done
  cp "$new/bin/leshy" "$bin/leshy.new"
  chmod 755 "$bin/leshy.new"
  mv -f "$bin/leshy.new" "$bin/leshy"
  echo "installed $version in $bin"
  sh "$new/share/menu.sh" "$bin/leshy" "$new/share/logo.svg"

  if [ -d "$HOME/.claude" ]; then
    mkdir -p "$HOME/.claude/skills/leshy"
    cp "$new/SKILL.md" "$HOME/.claude/skills/leshy/SKILL.md"
    echo "told Claude Code how to use it, in ~/.claude/skills/leshy"
  fi
  PATH=$PATH:/sbin:/usr/sbin ldconfig -p 2> /dev/null | grep -q 'libvulkan\.so\.1' ||
    echo "its window needs Vulkan, which was not found: $(packages)"
  command -v pasta > /dev/null ||
    echo "install passt too, or web pages open without a network of their own (see Security in the README)"
  case :$PATH: in
    *:"$bin":*) echo "open leshy from the app menu, or run leshy" ;;
    *) echo "$bin is not on your PATH: add it, or open leshy from the app menu" ;;
  esac
}

get_leshy
