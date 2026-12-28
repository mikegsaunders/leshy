#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

./build.sh
bin=$HOME/.local/bin
mkdir -p "$bin"
install -m 755 target/leshy "$bin/leshy.new"
mv "$bin/leshy.new" "$bin/leshy"
if [ "$(readlink "$bin/lsy")" = leshy ] || { [ ! -e "$bin/lsy" ] && ! command -v lsy > /dev/null; }; then
  ln -sfn leshy "$bin/lsy"
else
  echo "left lsy alone, as it is another command here"
fi
if [ -d "$HOME/.claude" ]; then
  install -Dm 644 skills/leshy/SKILL.md "$HOME/.claude/skills/leshy/SKILL.md"
  echo "told Claude Code how to use it, in ~/.claude/skills/leshy"
fi
echo "installed $bin/leshy from $(git describe --always --dirty)"
