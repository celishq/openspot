#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  open) openspot skin open ;;
  wear) openspot skin open "$(each photo | head -n 1)" ;;
esac
