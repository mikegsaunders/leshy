#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.blood/bin:$PATH" BLOOD_CC="$PWD/tools/wgpu-clang"
mkdir -p target
exec blood build "$@" leshy.main -o target/leshy
