#!/bin/sh
export LC_ALL=en_US.UTF-8
. "$OPENSPOT_SH"

# Makes a jq value safe for one line of a text block.
defs='def esc: gsub("\\\\"; "\\\\") | gsub("\n"; "\\n");'

# Tells you of the verdict on your spot that the event names: approved, rejected with the admin's reason, or removed by an admin.
tell() {
  printf '%s' "$1" | jq -r --arg spot "$2" '.[] | select(.spot == $spot) | [.state, .title, .version, (.reason // "")] | join("\t")' |
    while IFS="$(printf '\t')" read -r state title version reason; do
      case $state in
        approved) openspot notify --sound default --icon checkmark.seal --detail "Version $version is in the Store" "$title is approved" > /dev/null ;;
        rejected) openspot notify --sound default --icon xmark.seal --detail "$reason" "$title was rejected" > /dev/null ;;
        removed) [ -z "$reason" ] || openspot notify --sound default --icon minus.circle --detail "$reason" "$title was removed from the Store" > /dev/null ;;
      esac
    done
}

case "$1" in
  show | openspot.store.verdict)
    fault=$(mktemp)
    list=$(openspot store releases --json 2> "$fault") || list=
    said=$(cat "$fault")
    rm -f "$fault"
    if [ -z "$list" ]; then
      printf 'frame=\ntitle=Your Releases\n'
      openspot_kv detail "${said:-Openspot cannot read your releases.}"
      printf 'shown=false\n'
      exit 0
    fi
    [ "$1" = show ] || tell "$list" "$(value openspot.value)"
    count=$(printf '%s' "$list" | jq '[.[] | select(.state == "waiting")] | length')
    if [ "$count" -eq 0 ]; then
      printf 'frame=\ntitle=Your Releases\ndetail=None waiting for review\nshown=false\n'
      exit 0
    fi
    printf 'frame=\ntitle=Your Releases\ndetail=%s waiting for review\nshown=true\n\nbox=items\nrole=list\n\n' "$count"
    printf '%s' "$list" | jq -r "$defs"'
      .[] | select(.state == "waiting")
      | "item=\(.spot)\nparent=items\ntitle=\(.title | esc)\ndetail=Version \(.version) waiting for review\nicon=hourglass\nclose=false\n"'
    ;;
  press)
    openspot store open "$(value openspot.item)" > /dev/null
    ;;
esac
