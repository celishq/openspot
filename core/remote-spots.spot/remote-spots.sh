#!/bin/sh
. "$OPENSPOT_SH"

# Each server that you added, one address with its scheme a line.
servers="$OPENSPOT_DATA/servers"

# Prints the address of the server typed as $1 with its scheme: http on localhost, https elsewhere, as Openspot reads it.
address() {
  typed=${1%/}
  case "$typed" in
    *://*) printf '%s' "$typed" ;;
    localhost | localhost:* | localhost/*) printf 'http://%s' "$typed" ;;
    *) printf 'https://%s' "$typed" ;;
  esac
}

# Prints the host of the address $1, with its port.
host() {
  printf '%s' "$1" | sed -E 's#^[a-z]+://([^/]+).*#\1#'
}

# Prints your remote spots, one "address<TAB>title" a line.
mine() {
  openspot spot list | openspot_rows remote title | awk -F'\t' '$1 != ""'
}

# Prints the first page: a row for each server, with its count of spots or why it can't be read, then Add a server….
servers_page() {
  printf 'frame=\n'
  [ ! -s "$servers" ] || while read -r server; do
    if listed=$(openspot spot browse "$server" 2>&1); then
      count=$(printf '%s\n' "$listed" | grep -c '^item=')
      [ "$count" = 1 ] && words="1 spot" || words="$count spots"
      openspot_item "$server" "$(host "$server")" "$words" server.rack
    else
      openspot_item "$server" "$(host "$server")" "$listed" exclamationmark.triangle
    fi
    openspot_kv action "route push $server"
  done < "$servers"
  if [ -s "$servers" ]; then
    openspot_item add "Add a server…" "" plus
  else
    openspot_item add "Add a server…" "A server runs spots, and each you add is a remote spot" plus
  fi
  printf 'action=route push add\n'
}

# Prints the second page: the spots of the server $1, each with how many remote spots you added of it, or why the server can't be read.
server_page() {
  printf 'frame=\n'
  openspot_kv title "$(host "$1")"
  if ! listed=$(openspot spot browse "$1" 2>&1); then
    openspot_item "$1" "$(host "$1")" "$listed" exclamationmark.triangle
    return 0
  fi
  yours=$(mine)
  printf '%s\n' "$listed" | openspot_rows item title detail icon | awk -F'\t' '$1 != ""' | while IFS="$(printf '\t')" read -r spot title detail icon; do
    added=$(printf '%s\n' "$yours" | awk -F'\t' -v spot="$spot" '$1 == spot' | grep -c .)
    [ "$added" = 0 ] || detail="${detail:+$detail · }$added added"
    openspot_item "$spot" "$title" "$detail" "${icon:-globe}"
    openspot_kv action "route push $spot"
  done
}

# Prints the third page: what the spot $1 is, where it runs, your remote spots of it, and the name of the one that Create adds.
spot_page() {
  address=$1
  id=${address##*/}
  host=$(host "$address")
  found=$(openspot spot browse "${address%/spots/*}" 2>/dev/null | openspot_rows item title detail | awk -F'\t' -v address="$address" '$1 == address')
  title=$(printf '%s' "$found" | cut -f2)
  detail=$(printf '%s' "$found" | cut -f3)
  yours=$(mine | awk -F'\t' -v spot="$address" '$1 == spot { print $2 }' | paste -sd, - | sed 's/,/, /g')
  printf 'frame=\nclass=gap-inner\n'
  openspot_kv title "${title:-$id}"
  printf '\n'
  openspot_words about "${detail:-A spot on $host}" "Runs on $host. Each word you give it, with what you type or pick, goes there."
  if [ -n "$yours" ]; then
    printf '\n'
    openspot_words yours "Yours" "$yours"
  fi
  printf '\nfield=name\ntitle=Name\n'
  openspot_kv value "${title:-$id}"
  printf '\nbox=foot\nclass=card:hidden gap-inner pt-4\n\nbutton=create\nparent=foot\nclass=bg-accent\ntitle=Create\nshortcut=cmd+return\nclose=false\n'
}

case "$1" in
  show)
    route=$(value openspot.route)
    case "$route" in
      add)
        printf 'form=connect\ntitle=Add a server\nwait=Connecting\n\n'
        printf 'field=server\ntitle=Address\nplaceholder=example.com\nrequired=true\n'
        ;;
      */spots/*) spot_page "$route" ;;
      *://*) server_page "$route" ;;
      *) servers_page ;;
    esac
    ;;
  connect)
    server=$(address "$(value server)")
    if ! why=$(openspot spot browse "$server" 2>&1 >/dev/null); then
      openspot_kv error "$why"
      exit 0
    fi
    grep -qxF "$server" "$servers" 2>/dev/null || printf '%s\n' "$server" >> "$servers"
    openspot route push "$server" --replace
    ;;
  create)
    added=$(openspot spot add "$(value openspot.route)" --name "$(value name)" --yes) || exit 1
    id=$(printf '%s' "$added" | sed -n 's/^Added \(.*\)\.$/\1/p')
    openspot route close
    openspot panel top "$id" --select
    ;;
esac
