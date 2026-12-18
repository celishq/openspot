#!/bin/sh
. "$OPENSPOT_SH"

# Each server that you added, one address a line.
servers="$OPENSPOT_DATA/servers"

# Prints the spots of a server, each opening its own page, or an item that says why the server can't be read.
spots() {
  if listed=$(openspot spot browse "$1" 2>&1); then
    printf '%s\n' "$listed" | awk '$0 == "frame=" { next } { print } /^item=/ { print "action=route push " substr($0, 6) }'
    return 0
  fi
  openspot_item "$1" "$1" "$listed" exclamationmark.triangle
  return 1
}

# Prints the page of a spot on a server: what it is, where it runs, and the name of the portal that Create makes of it.
page() {
  address=$1
  id=${address##*/}
  host=$(printf '%s' "$address" | sed -E 's#^[a-z]+://([^/]+).*#\1#')
  found=$(openspot spot browse "${address%/spots/*}" 2>/dev/null | openspot_rows item title detail | awk -F'\t' -v address="$address" '$1 == address')
  title=$(printf '%s' "$found" | cut -f2)
  detail=$(printf '%s' "$found" | cut -f3)
  printf 'frame=\nclass=gap-inner\n'
  openspot_kv title "${title:-$id}"
  printf '\n'
  openspot_words about "${detail:-A spot on $host}" "Runs on $host. Each word you give it, with what you type or pick, goes there."
  printf '\nfield=name\ntitle=Name\n'
  openspot_kv value "${title:-$id}"
  printf '\nbox=foot\nclass=card:hidden gap-inner pt-4\n\nbutton=create\nparent=foot\nclass=bg-accent\ntitle=Create\nshortcut=cmd+return\nclose=false\n'
}

case "$1" in
  show)
    route=$(value openspot.route)
    case "$route" in
      http://* | https://*) page "$route" ;;
      add)
        printf 'form=connect\ntitle=Add a server\nwait=Connecting\n\n'
        printf 'field=server\ntitle=Address\nplaceholder=example.com\nrequired=true\n'
        ;;
      *)
        printf 'frame=\n\n'
        [ ! -s "$servers" ] || while read -r server; do spots "$server"; done < "$servers"
        if [ -s "$servers" ]; then
          openspot_item add "Add a server…" "" plus
        else
          openspot_item add "Add a server…" "A server runs spots, and each you add shows here as a portal" plus
        fi
        printf 'action=route push add\n'
        ;;
    esac
    ;;
  connect)
    server=$(value server)
    server=${server%/}
    if ! why=$(openspot spot browse "$server" 2>&1 >/dev/null); then
      openspot_kv error "$why"
      exit 0
    fi
    grep -qxF "$server" "$servers" 2>/dev/null || printf '%s\n' "$server" >> "$servers"
    openspot route back
    ;;
  create)
    added=$(openspot spot add "$(value openspot.route)" --name "$(value name)" --yes) || exit 1
    id=$(printf '%s' "$added" | sed -n 's/^Added \(.*\)\.$/\1/p')
    openspot route close
    openspot panel top "$id" --select
    ;;
esac
