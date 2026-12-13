#!/bin/sh
color=$(openspot color pick) || exit 1
[ -n "$color" ] || exit 0
printf '%s' "$color" | openspot clipboard copy
openspot notify "Copied $color"
