#!/bin/bash
# Uploads the current builds to the game's itch.io page with butler (itch.io's upload tool).
#   tools/publish_itch.sh            push what's in build/ now
#   tools/publish_itch.sh --export   export the Web, Windows and macOS presets first
# Needs, once: butler signed in (`butler login`, which opens itch.io in the browser), and the
# page's "user/game" in tools/itch_target.txt (the end of its URL: user.itch.io/game).
# Channels: web (the browser build, played on the page), windows, mac. butler only sends
# what changed, and itch keeps the page's embed settings (viewport, SharedArrayBuffer) as they are.
# The GitHub Pages build (tools/export_web.sh -> Hold_The_Line_Game/docs) is separate.

set -e
cd "$(dirname "$0")/.."
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
BUTLER=${BUTLER:-$(command -v butler || echo "$HOME/.local/bin/butler")}
TARGET=$(tr -d ' \n' < tools/itch_target.txt 2>/dev/null || true)
if [ -z "$TARGET" ]; then
	echo "publish_itch.sh: put the page's user/game in tools/itch_target.txt first" >&2
	exit 1
fi
if [ "$1" = "--export" ]; then
	rm -rf build/web build/windows build/macos
	mkdir -p build/web build/windows build/macos
	"$GODOT" --headless --path . --export-release "Web" build/web/index.html
	"$GODOT" --headless --path . --export-release "Windows" build/windows/HoldTheLine.exe
	"$GODOT" --headless --path . --export-release "macOS" build/macos/HoldTheLine.zip
	(cd build/windows && rm -f HoldTheLine-windows.zip && zip -q HoldTheLine-windows.zip HoldTheLine.exe)
	(cd build/web && rm -f ../HoldTheLine-web.zip && zip -q -r ../HoldTheLine-web.zip .)
fi
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)-$(git rev-parse --short HEAD)"   # (the version in project.godot, and the commit)
"$BUTLER" push build/web "$TARGET:web" --userversion "$VERSION"
"$BUTLER" push build/windows/HoldTheLine-windows.zip "$TARGET:windows" --userversion "$VERSION"
"$BUTLER" push build/macos/HoldTheLine.zip "$TARGET:mac" --userversion "$VERSION"
"$BUTLER" status "$TARGET"
