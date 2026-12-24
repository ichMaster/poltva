# Parts that the scripts in tools/ share. They read this file with ". tools/common.sh" from
# the folder of the project.

# What tools/build.sh writes last. The first line is the commit, the others are the checksums
# of all sources at the start of the build. Times of files would not do: Godot writes
# project.godot again during an export without changing it.
BUILT=build/Poltva.built

# Imports what has changed. Godot ends with 0 even if it could not import a file.
import_project() {
	IMPORT_LOG=$(mktemp)
	if godot --headless --path . --import >"$IMPORT_LOG" 2>&1 && ! grep -q 'ERROR:' "$IMPORT_LOG"; then
		rm -f "$IMPORT_LOG"
		return 0
	fi
	cat "$IMPORT_LOG" >&2
	rm -f "$IMPORT_LOG"
	echo "The import failed" >&2
	return 1
}

# Checksums of everything that goes into the build. Godot writes the .import and .uid files
# itself.
source_sums() {
	find project.godot export_presets.cfg tools/build.sh tools/common.sh actors audio autoload \
		data level materials models player shaders tools/probe -type f \
		! -name '*.m' ! -name '*.import' ! -name '*.uid' -print0 |
		LC_ALL=C sort -z | xargs -0 shasum
}

# Prints why build/Poltva.app does not hold the sources as they are now, or nothing.
why_build_is_old() {
	CHANGED=$(source_sums | diff "$BUILT" - | sed -n 's/^[<>] [0-9a-f]\{40\}  //p' | head -1)
	[ -z "$CHANGED" ] || echo "the build is older than the last change of $CHANGED"
}
