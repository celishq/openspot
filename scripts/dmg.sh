#!/bin/sh
set -e
app=$1
dmg=$2
volume=Openspot
stage=$(mktemp -d)
image=$stage/image.dmg
mount=

finish() {
  [ -z "$mount" ] || hdiutil detach "$mount" -quiet 2>/dev/null || true
  rm -rf "$stage"
}
trap finish EXIT

[ -d "$app" ] || { echo "No app at $app" >&2; exit 1; }
mkdir "$stage/disk"
ditto "$app" "$stage/disk/$volume.app"
ln -s /Applications "$stage/disk/Applications"
mkdir "$stage/disk/.background"
cp "$(dirname "$0")/../app/Icon/install-window.tiff" "$stage/disk/.background/window.tiff"
hdiutil detach "/Volumes/$volume" -quiet 2>/dev/null || true
hdiutil create -quiet -srcfolder "$stage/disk" -volname "$volume" -fs HFS+ -format UDRW -ov "$image"
mount=$(diskutil image attach --nobrowse "$image" | grep "/Volumes/$volume" | tail -1 | cut -f3-)
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$volume"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 860, 572}
    set theViewOptions to the icon view options of container window
    set arrangement of theViewOptions to not arranged
    set icon size of theViewOptions to 112
    set text size of theViewOptions to 13
    set background picture of theViewOptions to file ".background:window.tiff"
    set position of item "$volume.app" of container window to {174, 160}
    set position of item "Applications" of container window to {486, 160}
    close
    open
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT
sync
hdiutil detach "$mount" -quiet
mount=
rm -f "$dmg"
hdiutil convert -quiet "$image" -format ULFO -o "$dmg"
