# Parts that the scripts in tools/ share. They read this file with ". tools/common.sh" from
# the folder of the project.

# What tools/build.sh writes last. The first line is the commit, the others are the checksums
# of all sources at the start of the build. Times of files would not do: Godot writes
# project.godot again during an export without changing it.
BUILT=build/Poltva.built

# Without TERM the editor of Godot, which also does the import, first runs the whole profile of
# the user's zsh. That can take minutes or hang.
export TERM="${TERM:-dumb}"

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

# Checksums of everything that goes into the build, with the settings of the imports. Take them
# after import_project, because Godot adds what is missing in the .import files.
source_sums() {
	find project.godot default_bus_layout.tres export_presets.cfg tools/build.sh tools/common.sh actors audio autoload \
		data level materials menu models player shaders texts tools/probe tools/icon/icon.icns tools/icon/icon.png -type f \
		! -name '*.m' ! -name '*.uid' ! -name '.DS_Store' -print0 |
		LC_ALL=C sort -z | xargs -0 shasum
}

# Prints why build/Poltva.app does not hold the sources as they are now, or nothing.
why_build_is_old() {
	CHANGED=$(source_sums | diff "$BUILT" - | sed -n 's/^[<>] [0-9a-f]\{40\}  //p' | head -1)
	[ -z "$CHANGED" ] || echo "the build is older than the last change of $CHANGED"
}

# Names the pieces of the music that are missing, and fails if there are any. They are not in git.
has_all_music() {
	MISSING=
	for PIECE in $(sed -n '/^seconds/,/^})/s/^&"\([a-z_0-9]*\)".*/\1/p' audio/music/pieces.tres); do
		[ -f "audio/music/$PIECE.ogg" ] || MISSING="$MISSING $PIECE"
	done
	[ -z "$MISSING" ] || {
		echo "audio/music/ does not hold$MISSING; see audio/music/README.md" >&2
		return 1
	}
}

# export_release <preset> <the build> <its package> <driver whose shaders it holds> <log>
# Exports the release build and checks what Godot does not notice.
export_release() {
	# Godot keeps the compiled shaders here and does not notice when a shader or a setting changes.
	rm -rf .godot/exported
	BEFORE=$(source_sums)
	godot --path . --export-release "$1" "$2" >"$5" 2>&1 || {
		cat "$5" >&2
		return 1
	}
	# Two messages are known and harmless. Without Xcode the shaders are compiled only halfway,
	# to a form that every Mac can finish. And the engine asks every particle system for four
	# meshes, also if it has fewer.
	if grep -E 'ERROR|WARNING' "$5" | grep -v -e 'Metal shader baking limited to SPIR-V' \
		-e 'Index p_pass = [0-9] is out of bounds' >&2; then
		echo "The export for $1 reported errors or warnings" >&2
		return 1
	fi
	# While it compiles the shaders, Godot can decide to pack a picture that is used in 3D, with a loss.
	[ "$BEFORE" = "$(source_sums)" ] || {
		echo "The export for $1 has changed sources, see git status" >&2
		return 1
	}
	grep -q "\.$4\.cache" "$3" || {
		echo "$3 holds no compiled shaders" >&2
		return 1
	}
	# The game reads these files by their path, so the export does not notice if one is missing.
	for FILE in level/*.json data/*.json level/navigation/*; do
		case $FILE in
			*'*'* | *.uid | *.import) continue ;;
		esac
		LC_ALL=C grep -q -a -F "$FILE" "$3" || {
			echo "$3 does not hold $FILE; see the filters in export_presets.cfg" >&2
			return 1
		}
	done
}
