#!/bin/zsh
set -eu
cd "$(dirname "$0")"
cache=$(python3 attach.py --cache)
xcrun clang++ -O3 -std=c++17 -fobjc-arc -framework Metal -framework Foundation native/render.mm -o "$cache/renderE"
