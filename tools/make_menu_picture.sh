#!/bin/sh
# Takes the picture behind the main menu again, menu/backdrop.jpg: the hall from the first
# viewpoint of level/hall_layout.json. Run it when the look of the hall has changed. A window
# opens for some seconds.
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
FOLDER=$(mktemp -d)
trap 'rm -rf "$FOLDER"' EXIT
tools/capture.sh "$FOLDER" working >"$FOLDER/log" 2>&1 || {
	cat "$FOLDER/log" >&2
	exit 1
}
sips -s format jpeg -s formatOptions 88 "$FOLDER/working_1_arrival.png" --out menu/backdrop.jpg >/dev/null
import_project
echo "Wrote menu/backdrop.jpg"
