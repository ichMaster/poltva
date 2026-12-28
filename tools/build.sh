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
has_all_music || [ "${1:-}" = --without-music ] || exit 1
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
export_release macOS build/Poltva.app build/Poltva.app/Contents/Resources/Poltva.pck metal "$LOG"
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
