#!/bin/sh
# Renders the icon of the app with Blender: tools/icon/icon.icns for the build, tools/icon/icon.ico for
# the one for Windows, and tools/icon/icon.png for the window of a game that runs from the project. It
# takes about a minute and needs ffmpeg for the second.
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
FOLDER=$(mktemp -d)
trap 'rm -rf "$FOLDER"' EXIT
draw() {
	blender --background --python-exit-code 1 --python tools/icon/make_icon.py -- "$@" >"$FOLDER/log" 2>&1 || {
		cat "$FOLDER/log" >&2
		exit 1
	}
}
draw 1024 "$FOLDER/large.png"
draw small 256 "$FOLDER/small.png"
mkdir "$FOLDER/icon.iconset"
# scale <from> <pixels> <name>
scale() {
	sips -z "$2" "$2" "$FOLDER/$1.png" --out "$FOLDER/icon.iconset/icon_$3.png" >/dev/null
}
scale small 16 16x16
scale small 32 16x16@2x
scale small 32 32x32
scale small 64 32x32@2x
scale large 128 128x128
scale large 256 128x128@2x
scale large 256 256x256
scale large 512 256x256@2x
scale large 512 512x512
scale large 1024 512x512@2x
iconutil --convert icns --output tools/icon/icon.icns "$FOLDER/icon.iconset"
cp "$FOLDER/icon.iconset/icon_256x256.png" tools/icon/icon.png
# The sizes that Windows shows. Only the largest may be packed.
scale small 48 48x48
scale small 64 64x64
set --
for SIZE in 16 32 48 64 128 256; do
	set -- "$@" -i "$FOLDER/icon.iconset/icon_${SIZE}x$SIZE.png"
done
ffmpeg -hide_banner -loglevel error -y "$@" -map 0 -map 1 -map 2 -map 3 -map 4 -map 5 \
	-c:v bmp -pix_fmt bgra -c:v:5 png -pix_fmt:v:5 rgba tools/icon/icon.ico
import_project
echo "Wrote tools/icon/icon.icns, tools/icon/icon.ico and tools/icon/icon.png"
