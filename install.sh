#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

./build.sh
bin=$HOME/.local/bin
mkdir -p "$bin"
install -m 755 target/leshy "$bin/leshy.new"
mv "$bin/leshy.new" "$bin/leshy"
linux/menu.sh "$bin/leshy" logo.svg
if [ -d "$HOME/.claude" ]; then
  install -Dm 644 skills/leshy/SKILL.md "$HOME/.claude/skills/leshy/SKILL.md"
  echo "told Claude Code how to use it, in ~/.claude/skills/leshy"
fi
echo "installed $bin/leshy from $(git describe --always --dirty)"
command -v pasta > /dev/null || echo "install passt too, or web pages open without a network of their own (see Security in README.md)"
