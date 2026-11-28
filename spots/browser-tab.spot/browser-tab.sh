#!/bin/sh
# Offers the front tab of the browser in front in the panel's field, where Tab offers it to each spot that takes a link.
# It shows its chip when the panel opens over a browser, and reads the tab only when Tab picks the chip, with the
# browser's bundle ID as input.value.
. "$OPENSPOT_SH"
case "$1" in
  show) openspot attachment offer ;;
  attachment.pick) tab=$(openspot browser tab "$(value input.value)") && printf '%s\n' "$tab" | openspot attachment add ;;
esac
