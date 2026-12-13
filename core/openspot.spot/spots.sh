#!/bin/sh
. "$OPENSPOT_SH"

# /spots lists every spot of yours, the ones off the panel first; Add to panel puts one at the top of the panel.
case "$1" in
  edit) exec openspot panel edit --tab spots ;;
  command|show)
    openspot panel list
    printf 'button=pin\ntitle=Add to panel\nicon=pin\nclose=false\n'
    ;;
  pin) exec openspot panel top "$(value openspot.item)" ;;
  *)
    echo 'Spots cannot do that.' >&2
    exit 1
    ;;
esac
