#!/bin/sh
export LC_ALL=en_US.UTF-8
. "$OPENSPOT_SH"

case "$1" in
  show | openspot.store.update)
    list=$(openspot store list --json 2> /dev/null) || list=
    count=$(printf '%s' "${list:-[]}" | jq '[.[] | select(.copy == "update")] | length')
    if [ "$count" -eq 0 ]; then
      printf 'frame=\ntitle=Store Updates\ndetail=Your spots are up to date\nshown=false\n'
      exit 0
    fi
    if [ "$count" -eq 1 ]; then said="1 of your spots"; else said="$count of your spots"; fi
    [ "$1" = show ] || openspot notify --icon arrow.down.circle --action update --detail "$said" "Updates in the Store" > /dev/null
    printf 'frame=\ntitle=Store Updates\ndetail=%s\nshown=true\n' "$said"
    ;;
  press | update)
    exec openspot store update
    ;;
esac
