#!/bin/sh
# Cuts the icon of the app out of the poster, tools/poster/: Myroslava, who looks back over her shoulder.
# Writes tools/icon/icon.icns for the build, tools/icon/icon.ico for the one for Windows, and
# tools/icon/icon.png for the window of a game that runs from the project. Needs ffmpeg.
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
FOLDER=$(mktemp -d)
trap 'rm -rf "$FOLDER"' EXIT
POSTER="tools/poster/Темноволоса героїня в підземному тунелі.png"
# The form that macOS expects, from the template of Apple: a plate of 824 of 1024 pixels, with corners of 185.4.
INSIDE="hypot(max(abs(X-411.5)-226.6,0),max(abs(Y-411.5)-226.6,0))"
PLATE="255*clip(185.9-$INSIDE,0,1)"
# cut_out <name> <side> <x> <y> <curve> <saturation>: this square of the poster on the plate. The poster is dark, so
# the curve makes it brighter.
cut_out() {
	ffmpeg -hide_banner -loglevel error -y -i "$POSTER" -frames:v 1 -vf "crop=$2:$2:$3:$4,scale=824:824:flags=lanczos,\
curves=all='$5',eq=saturation=$6,format=rgba,geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='$PLATE',\
pad=1024:1024:100:100:color=0x00000000" "$FOLDER/$1.png"
}
# Up to 64 pixels only her head, so that her face can be recognised, and brighter still.
cut_out large 500 420 75 "0/0 0.25/0.35 0.6/0.74 1/1" 1.1
cut_out small 310 492 100 "0/0 0.2/0.36 0.6/0.8 1/1" 1.2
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
