#!/bin/sh
# Exports the release build to build/Poltva.app, for Apple Silicon. Its signature is valid but
# names nobody, and Apple has not checked the app: this Mac opens it at once, another one only
# after its user has allowed it, see README.md. A window opens for a moment: Godot can only
# compile the shaders into the build with a graphics driver. Without them the first start of a
# build takes about 20 seconds.
#   tools/build.sh                   fails if a piece of the music is missing, which is not in git
#   tools/build.sh --without-music   builds without the missing pieces
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
MISSING=
for PIECE in $(sed -n '/^seconds/,/^})/s/^&"\([a-z_0-9]*\)".*/\1/p' audio/music/pieces.tres); do
	[ -f "audio/music/$PIECE.ogg" ] || MISSING="$MISSING $PIECE"
done
if [ -n "$MISSING" ]; then
	echo "build.sh: audio/music/ does not hold$MISSING; see audio/music/README.md" >&2
	[ "${1:-}" = --without-music ] || exit 1
fi
rm -rf build/Poltva.app "$BUILT"
mkdir -p build
LOG=$(mktemp)
SOURCES=$(mktemp)
# A build that failed halfway must not stay behind and look like a good one.
trap '[ -f "$BUILT" ] || rm -rf build/Poltva.app; rm -f "$LOG" "$SOURCES"' EXIT
REVISION=$(git rev-parse --short HEAD 2>/dev/null || true)
[ -z "$(git status --porcelain 2>/dev/null)" ] || REVISION="$REVISION with changes"
import_project
source_sums >"$SOURCES"
# Godot keeps the compiled shaders here and does not notice when a shader or a setting changes.
rm -rf .godot/exported
godot --path . --export-release macOS build/Poltva.app >"$LOG" 2>&1 || {
	cat "$LOG" >&2
	exit 1
}
# Two messages are known and harmless. Without Xcode the shaders are compiled only halfway,
# to a form that every Mac can finish. And the engine asks every particle system for four
# meshes, also if it has fewer.
if grep -E 'ERROR|WARNING' "$LOG" | grep -v -e 'Metal shader baking limited to SPIR-V' \
	-e 'Index p_pass = [0-9] is out of bounds' >&2; then
	echo "build.sh: the export reported errors or warnings" >&2
	exit 1
fi
grep -q '\.metal\.cache' build/Poltva.app/Contents/Resources/Poltva.pck || {
	echo "build.sh: the build holds no compiled shaders" >&2
	exit 1
}
# The game reads these files by their path, so the export does not notice if one is missing.
for FILE in level/*.json data/*.json level/navigation/*; do
	case $FILE in
		*'*'* | *.uid | *.import) continue ;;
	esac
	LC_ALL=C grep -q -a -F "$FILE" build/Poltva.app/Contents/Resources/Poltva.pck || {
		echo "build.sh: the build does not hold $FILE; see the filters in export_presets.cfg" >&2
		exit 1
	}
done
# The official template of Godot holds the engine for both architectures, and an export for only
# one of them needs a template of one's own. Only Apple Silicon is a target, and without the
# other half the app is about 88 MB smaller. The list of what it runs on has to say the same.
BINARY=$(ls build/Poltva.app/Contents/MacOS/*)
lipo "$BINARY" -thin arm64 -output build/arm64.tmp
mv build/arm64.tmp "$BINARY"
INFO=build/Poltva.app/Contents/Info.plist
plutil -replace LSArchitecturePriority -json '["arm64"]' "$INFO"
plutil -remove LSMinimumSystemVersionByArchitecture.x86_64 "$INFO"
# Every change after this one would break the signature.
codesign --force --deep --sign - build/Poltva.app
codesign --verify --deep --strict build/Poltva.app || {
	echo "build.sh: the signature of the build is not valid" >&2
	exit 1
}
{ echo "$REVISION"; cat "$SOURCES"; } >"$BUILT"
echo "Built build/Poltva.app"
