#!/bin/sh
export LC_ALL=en_US.UTF-8
. "$OPENSPOT_SH"

case "$1" in
  show | openspot.store.update)
    fault=$(mktemp)
    list=$(openspot store list --json 2> "$fault") && said= || said=$(cat "$fault")
    rm -f "$fault"
    count=$(printf '%s' "${list:-[]}" | jq '[.[] | select(.copy == "update")] | length')
    if [ "$count" -eq 0 ]; then
      printf 'frame=\ntitle=Store Updates\n'
      openspot_kv detail "${said:-Your spots are up to date}"
      printf 'shown=false\n'
      exit 0
    fi
    if [ "$count" -eq 1 ]; then said="1 of your spots"; news="1 of your spots has an update"; else said="$count of your spots"; news="$count of your spots have updates"; fi
    [ "$1" = show ] || openspot notify --icon arrow.down.circle --action update --detail "Click to update all from the Store." "$news" > /dev/null
    printf 'frame=\ntitle=Store Updates\ndetail=%s\nshown=true\n' "$said"
    ;;
  press | update)
    exec openspot store update
    ;;
esac
