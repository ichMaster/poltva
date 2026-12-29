#!/bin/sh
# Makes what other people install the game with, in build/installers/: a disk image for macOS and an
# installer for Windows. Neither names an author whom Apple or Microsoft has checked, so both systems
# warn before the first start; README.md says what to do then. A README for the players lies beside them,
# from tools/installer/release.md, which is also the text of the release on GitHub.
#   tools/make_installers.sh                   both
#   tools/make_installers.sh --mac             only one of them
#   tools/make_installers.sh --windows
#   tools/make_installers.sh --without-music   as in tools/build.sh, also together with one of the others
# The build for macOS is made again if it is older than the sources. The one for Windows always is: it
# needs the export templates of Godot, and NSIS ("brew install makensis"). Like tools/build.sh it opens a
# window for a moment to compile the shaders.
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
MAC=1 WINDOWS=1 MUSIC=
for ARGUMENT; do
	case $ARGUMENT in
		--mac) WINDOWS= ;;
		--windows) MAC= ;;
		--without-music) MUSIC=--without-music ;;
		*)
			echo "make_installers.sh: unknown argument $ARGUMENT" >&2
			exit 2
			;;
	esac
done
[ -n "$MAC$WINDOWS" ] || {
	echo "make_installers.sh: --mac and --windows exclude each other; without both it makes both" >&2
	exit 2
}
has_all_music || [ -n "$MUSIC" ] || exit 1
[ -z "$WINDOWS" ] || command -v makensis >/dev/null || {
	echo "make_installers.sh: NSIS is missing: brew install makensis" >&2
	exit 1
}
VERSION=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)
TO=$PWD/build/installers
WORK=$(mktemp -d)
MOUNTED=
trap '[ -z "$MOUNTED" ] || hdiutil detach -quiet "$MOUNTED"; rm -rf "$WORK"' EXIT
mkdir -p "$TO"

# add_help <file in tools/installer> <its name in the disk image>
add_help() {
	cp "tools/installer/$1" "$WORK/image/$2"
	# TextEdit would guess another encoding.
	xattr -w com.apple.TextEncoding 'utf-8;134217984' "$WORK/image/$2"
}

if [ -n "$MAC" ]; then
	[ -d build/Poltva.app ] && [ -f "$BUILT" ] && [ -z "$(why_build_is_old)" ] || tools/build.sh $MUSIC
	IMAGE=$TO/Poltva-$VERSION-mac.dmg
	mkdir "$WORK/image"
	ditto build/Poltva.app "$WORK/image/Poltva.app"
	ln -s /Applications "$WORK/image/Applications"
	# The image tells Finder no places for its icons, so Finder puts them in rows without an overlap.
	add_help how_to_open_on_mac.txt "Як встановити.txt"
	add_help how_to_open_on_mac_en.txt "How to install.txt"
	rm -f "$IMAGE"
	hdiutil create -quiet -volname Poltva -srcfolder "$WORK/image" -fs HFS+ -format ULMO "$IMAGE"
	# What comes out of it has to be the build, with its signature.
	mkdir "$WORK/mounted"
	hdiutil attach -quiet -nobrowse -readonly -mountpoint "$WORK/mounted" "$IMAGE"
	MOUNTED=$WORK/mounted
	codesign --verify --deep --strict "$MOUNTED/Poltva.app"
	diff -r build/Poltva.app "$MOUNTED/Poltva.app"
	hdiutil detach -quiet "$MOUNTED"
	MOUNTED=
	echo "Made ${IMAGE#"$PWD"/}"
fi

if [ -n "$WINDOWS" ]; then
	INSTALLER=$TO/Poltva-$VERSION-windows-setup.exe
	rm -rf build/windows
	mkdir -p build/windows
	import_project
	export_release Windows build/windows/Poltva.exe build/windows/Poltva.pck vulkan "$WORK/log"
	rm -f "$INSTALLER"
	# Without a language with UTF-8 in the shell makensis ends with std::bad_alloc.
	LC_ALL=en_US.UTF-8 makensis -V2 -WX -INPUTCHARSET UTF8 "-DVERSION=$VERSION" "-DFROM=$PWD/build/windows" "-DTO=$INSTALLER" \
		tools/installer/poltva.nsi
	echo "Made ${INSTALLER#"$PWD"/}"
fi

sed "s/@VERSION@/$VERSION/g" tools/installer/release.md >"$TO/README.md"
echo "Made ${TO#"$PWD"/}/README.md"
