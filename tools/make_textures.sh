#!/bin/sh
# Makes the textures in materials/textures/ and those of the water in shaders/ again, always the
# same from fixed seeds, and imports them. Exit code 0 means that all of them were written.
#   tools/make_textures.sh                 all of them
#   tools/make_textures.sh brick water     only these
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
SURFACES=
WATER=
[ $# -gt 0 ] || WATER=1
for NAME in "$@"; do
	if [ "$NAME" = water ]; then WATER=1; else SURFACES="$SURFACES $NAME"; fi
done
if [ $# -eq 0 ] || [ -n "$SURFACES" ]; then
	# shellcheck disable=SC2086  # one word for each texture
	godot --headless --path . -s res://tools/textures/make_textures.gd -- $SURFACES
fi
[ -z "$WATER" ] || godot --headless --path . -s res://shaders/water_textures.gd
import_project
