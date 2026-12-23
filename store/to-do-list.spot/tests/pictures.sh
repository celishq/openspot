#!/bin/sh
# Draws the pictures of the looks again when the code that draws a sheet has changed since they were drawn, and does nothing
# otherwise. `pictures.sh check` draws nothing, and fails when they are old. The windows it pictures show for a few seconds.
set -e
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer LC_ALL=C
cd "$(dirname "$0")/.."
light=../../docs/images/wallpapers/4.webp
dark=../../docs/images/wallpapers/2.webp
sum=$(find sources sheet desk looks confetti tests/pictures.swift tests/pictures.sh "$light" "$dark" -type f ! -name ".*" | sort | tr '\n' '\0' | xargs -0 shasum -a 256 | shasum -a 256 | cut -d ' ' -f 1)
[ "$sum" != "$(cat tests/pictures.sum 2>/dev/null)" ] || exit 0
if [ "$1" = check ]; then
  echo "The pictures of the looks are older than the code of the sheets. Run make spots-install S=to-do-list." >&2
  exit 1
fi
echo "Drawing the pictures of To-Do List"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
mkdir "$out/pictures"
xcrun swiftc -parse-as-library -module-name Pictures -target "$(uname -m)-apple-macos26.0" -o "$out/draw" \
  tests/pictures.swift sources/*.swift sheet/*.swift desk/*.swift looks/*.swift confetti/*.swift
"$out/draw" "$light" "$dark" "$out/pictures"
for old in pictures/*.jpg; do
  new="$out/$old"
  if [ ! -s "$new" ]; then
    echo "Couldn't draw $old, so the old pictures stay. Allow Screen Recording for your terminal in System Settings, then try again." >&2
    exit 1
  fi
  sips -Z 720 -s formatOptions 80 "$new" >/dev/null
done
cp "$out"/pictures/*.jpg pictures/
echo "$sum" > tests/pictures.sum
