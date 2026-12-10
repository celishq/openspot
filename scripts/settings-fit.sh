#!/bin/sh
set -e
cd "$(dirname "$0")/.."
app=${OPENSPOT_APP:-.temp/dd/Build/Products/Debug/Openspot Nightly.app/Contents/MacOS/OpenspotNightly}
work=$PWD/.temp/settings-fit
tokens=app/Core/Theme/SpotTokens+Parts.swift
token() { sed -n "s/.*static let $1[^=]*= *\(CGSize(width: \)\{0,1\}\([0-9.]*\).*/\2/p" "$tokens"; }
rm -rf "$work"
mkdir -p "$work/spots" "$work/config" "$work/core"
cp -R store/agenda.spot "$work/spots/"
"$app" --spots "$work/spots" --config "$work/config" --core "$work/core" render settings --at spot/agenda --smallest --light "$work/agenda.png"
pixels=$(sips -g pixelWidth "$work/agenda.png" | awk '/pixelWidth/ {print $2}')
dpi=$(sips -g dpiWidth "$work/agenda.png" | awk '/dpiWidth/ {print $2}')
swift scripts/settings-fit.swift "$work/agenda.png" "$(echo "$pixels * 72 / $dpi" | bc -l)" 0 "$(token pageMargin)"
