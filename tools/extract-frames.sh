#!/usr/bin/env bash
# Export frame-accurate stills from the public 4K movies. Zero-based frame numbers.
set -euo pipefail
if [[ $# != 2 || ! -d "$1" || -e "$2" || -L "$2" ]]; then
  echo "Usage: $0 MOVIE_DIRECTORY NEW_OUTPUT_DIRECTORY" >&2
  exit 2
fi
export LC_ALL=C
source_dir="$(cd "$1" && pwd -P)"
for name in Voyager Voyager-Signal Voyager-Psychedelic; do
  test -f "$source_dir/$name-4K.mp4" || { echo "Missing $name-4K.mp4" >&2; exit 1; }
done
mkdir -- "$2"
dest="$(cd "$2" && pwd -P)"
accel=()
if [[ "$(uname -s)" == Darwin ]]; then accel=(-hwaccel videotoolbox); fi
for cut in classic signal psychedelic; do
  case "$cut" in
    classic) movie=Voyager ;;
    signal) movie=Voyager-Signal ;;
    psychedelic) movie=Voyager-Psychedelic ;;
  esac
  while read -r slug number; do
    pts=$((number * 1001))
    at="$(awk -v pts="$pts" 'BEGIN { printf "%.6f", pts / 60000 - 0.000002 }')"
    out="$dest/$slug-$cut.jpg"
    info="$(ffmpeg -nostdin -hide_banner -n "${accel[@]}" -threads 1 -filter_threads 1 \
      -ss "$at" -copyts -i "$source_dir/$movie-4K.mp4" -map 0:v:0 -map_metadata -1 -an \
      -frames:v 1 -vf 'showinfo=checksum=0,scale=1280:720:flags=lanczos:in_color_matrix=bt709:out_color_matrix=bt601,format=yuvj420p' \
      -fps_mode passthrough -c:v mjpeg -q:v 2 -threads 1 -update 1 "$out" 2>&1)" || { echo "$info" >&2; exit 1; }
    if ! grep -Eq "n: *0 pts: *$pts " <<< "$info" || [[ ! -s "$out" ]]; then
      echo "Unexpected frame in $movie at $number" >&2
      exit 1
    fi
    echo "$slug  $cut  $number"
  done <<'LIST'
needle 257
record 1621
departure 2608
jupiter 3487
pele 4890
saturn 6076
turn 8443
crossing 10705
radio 11252
LIST
done
