#!/bin/sh
# Renders the icon of the app with Blender: tools/icon/icon.icns for the build, and
# tools/icon/icon.png for the window of a game that runs from the project. It takes about a minute.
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
import_project
echo "Wrote tools/icon/icon.icns and tools/icon/icon.png"
