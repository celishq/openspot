#!/bin/sh
. "$TASKS/checks.sh"
lint || exit 1
made=$(cat "$TASKS/new-spot-build/build")
grep -qE '^state *= *"draft"' "$PLACE/spots/$made.spot/spot.toml" || { echo "the draft line is gone"; exit 1; }
[ "$(ls -d "$PLACE"/spots/*.spot | wc -l | tr -d ' ')" = 1 ] || { echo "another spot folder"; exit 1; }
