#!/bin/zsh
set -eu
cd "$(dirname "$0")"
cache=$(python3 attach.py --cache)
cd shaders
{
  sed '/#include "rhythm.metal"/,$d' base.metal
  cat rhythm.metal sourceLight.metal
  sed '1,/#include "rhythm.metal"/d' base.metal
  cat worlds.metal record.metal phenomena.metal glass.metal stylus.metal scene.metal \
      caldera.metal particles.metal field.metal prism.metal signalPost.metal post.metal
} > "$cache/filmE.metal"
xcrun -sdk macosx metal -std=metal3.1 -fsyntax-only "$cache/filmE.metal"
