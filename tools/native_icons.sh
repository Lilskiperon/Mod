#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
dest=wotn/assets
mkdir -p "$dest"
temp=$(mktemp -d)
trap 'rm -f "$temp/icon.png"; rmdir "$temp"' EXIT
for n in 1 3 5; do
  magick "model/zharik-$n.png" -trim +repage -resize 104x145 -gravity center -background none -extent 106x147 -strip "PNG32:$dest/tykvik$n.png"
done
magick model/zharik-3.png -resize 142 -gravity north -crop 106x147+0+0 +repage -background none -extent 106x147 -strip "PNG32:$dest/face_tykvik.png"
magick model/zharik-5.png -resize 98 -gravity center -crop 52x52+0+14 +repage -strip "PNG32:$dest/heroitem_zharik_seed.png"
for key in shot storm dew; do
  inkscape "model/icons/$key.svg" -w 256 -o "$temp/icon.png"
  base=$dest/ba1_tk_${key}_
  for state in normal disabled onmouse onpress small; do
    size=44
    color=100,100
    case "$state" in
      disabled) color=60,10 ;;
      onmouse) color=123,117 ;;
      onpress) color=80,133 ;;
      small) size=26 ;;
    esac
    magick "$temp/icon.png" -resize "$size" -modulate "$color" -strip "PNG32:$base$state.png"
  done
done
