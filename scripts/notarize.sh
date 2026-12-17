#!/bin/sh
set -u
dmg=$1
profile=$2
log=$3
xcrun notarytool submit "$dmg" --keychain-profile "$profile" --wait 2>&1 | tee "$log"
if ! grep -q 'status: Accepted' "$log"; then
  id=$(sed -n 's/^ *id: //p' "$log" | head -n 1)
  [ -z "$id" ] || xcrun notarytool log "$id" --keychain-profile "$profile" 2>&1 | tee -a "$log"
  echo "Apple did not accept $dmg. The lines above say why, and $log keeps them." >&2
  exit 1
fi
xcrun stapler staple "$dmg"
