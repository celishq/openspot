#!/bin/sh
. "$OPENSPOT_SH"
item=$(value openspot.route)
spot=${item%/*}
setting=${item##*/}

# Prints the title of the action whose shortcut the page records.
action() {
  openspot setting list --spot "$spot" | awk -v row="$item" '
    /^item=/ { found = substr($0, 6) == row }
    found && /^title=/ { print substr($0, 7); exit }
  '
}

# Prints the page: the keys, or the field that records them with an argument, then Save and Record another key.
page() {
  printf 'frame=%s\n\nbox=guide\nrole=guide\ntitle=Press its keys\n' "$item"
  openspot_kv detail "They run $(action) from any app."
  printf '\nbox=body\nparent=guide\nclass=pt-3\n'
  printf '\nfield=key\nparent=body\nclass=h-32\ntype=shortcut\n'
  openspot_kv value "$1"
  if [ -n "${2-}" ]; then printf 'recording=true\n'; else printf 'recording=false\n'; fi
  printf '\nbutton=save\nparent=guide\ntitle=Use these keys\nclass=bg-accent\nclose=false\n'
  printf '\nbutton=record\nparent=guide\ntitle=Record other keys\nshortcut=backspace\nclose=false\n'
}

case "$1" in
  show)
    [ -n "$item" ] || exit 0
    now=$(openspot setting get --spot "$spot" "$setting") || exit 1
    if [ -n "$now" ]; then page "$now"; else page '' recording; fi
    ;;
  key) page "$(value openspot.value)" ;;
  record) page "$(value key)" recording ;;
  save)
    keys=$(value key)
    if [ -n "$keys" ]; then openspot setting set --spot "$spot" "$setting" "$keys" || exit 1; fi
    openspot route close
    ;;
  *)
    echo 'Shortcut cannot do that.' >&2
    exit 1
    ;;
esac
