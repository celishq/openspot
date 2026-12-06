#!/bin/sh
# Puts the front tab of the browser in front in the panel's field, with its title, where Tab offers it to each spot that
# takes a link. It reads the tab only when Tab picks its attachment over a browser, whose bundle ID comes as input.openspot.value.
. "$OPENSPOT_SH"
case "$1" in
  openspot.attachment.pick) tab=$(openspot browser tab "$(value openspot.value)") && printf '%s\n' "$tab" | openspot attachment add ;;
esac
