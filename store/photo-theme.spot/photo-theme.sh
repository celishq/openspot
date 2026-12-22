#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  open) openspot theme edit ;;
  wear) openspot theme edit --picture "$(each photo | head -n 1)" ;;
esac
