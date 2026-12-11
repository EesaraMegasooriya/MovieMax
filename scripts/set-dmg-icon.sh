#!/bin/sh
# Give the built .dmg file(s) the MovieMax icon in Finder.
# Usage: sh scripts/set-dmg-icon.sh [file.dmg ...]   (defaults to dist/*.dmg)
#
# Note: a custom file icon is stored in macOS file metadata. It stays when the
# file is copied, zipped or AirDropped between Macs, but web uploads/downloads
# drop it, so a downloaded .dmg shows the standard disk-image icon again.
set -e
cd "$(dirname "$0")/.."
ICON="$(pwd)/build/icon.icns"
[ "$#" -eq 0 ] && set -- dist/*.dmg

for f in "$@"; do
  [ -f "$f" ] || continue
  abs="$(cd "$(dirname "$f")" && pwd)/$(basename "$f")"
  osascript -l JavaScript -e '
    ObjC.import("AppKit");
    function run(argv) {
      const img = $.NSImage.alloc.initWithContentsOfFile(argv[0]);
      const ok = $.NSWorkspace.sharedWorkspace.setIconForFileOptions(img, argv[1], 0);
      return ok ? "icon set: " + argv[1] : "FAILED: " + argv[1];
    }' "$ICON" "$abs"
done
