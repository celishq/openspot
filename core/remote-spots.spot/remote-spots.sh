#!/bin/sh
. "$OPENSPOT_SH"

# The servers that an earlier build kept itself, one a line, some as you typed them. Openspot keeps them now.
moved="$OPENSPOT_DATA/servers"

# Prints the host of the address $1, with its port.
host() {
  printf '%s' "${1#*://}" | cut -d/ -f1
}

# Prints your remote spots, one "address<TAB>title" a line.
mine() {
  openspot spot list | openspot_rows remote title | awk -F'\t' '$1 != ""'
}

# Prints the host of each server you added.
kept() {
  openspot server list | openspot_rows item | awk '$0 != ""'
}

# Hands each server that an earlier build kept to Openspot.
move_kept() {
  [ -f "$moved" ] || return 0
  sed -e 's|^[a-z]*://||' -e 's|/.*||' "$moved" | awk '$0 != "" && !seen[$0]++' | while read -r server; do
    openspot server add "$server" > /dev/null
  done
  rm -f "$moved"
}

# Prints one step of how remote spots work: its symbol, then its words.
step() {
  printf '\nbox=%s\nparent=steps\nclass=flex-row items-center gap-3\n' "$1"
  printf '\npicture=%s-icon\nparent=%s\nclass=size-4 shrink-0 text-accent\nvalue=%s\n' "$1" "$1" "$2"
  printf '\ntext=%s-words\nparent=%s\nclass=grow\nvalue=%s\n' "$1" "$1" "$3"
}

# Prints the first page while you have no server: what a remote spot is, how you add one, then Add a server.
guide_page() {
  printf 'frame=\nclass=gap-0\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  printf '\ntext=title\nparent=head\nclass=font-heading\nvalue=Use spots that run on a server\n'
  printf '\ntext=detail\nparent=head\nclass=font-subheading text-secondary\nvalue=%s\n' "A server runs spots for you. Each one you add is a remote spot."
  printf '\nbox=steps\nclass=gap-3 px-1.5 pt-4\n'
  step server network 'Add a server by its address'
  step pick square.grid.2x2 'Choose one of the spots it runs'
  step name character.cursor.ibeam 'Name it, and it shows on your panel'
  step send paperplane 'What you type goes to that server'
  printf '\nbox=end\nclass=gap-inner pt-4\n'
  printf '\nbutton=add\nparent=end\ntitle=Add a server\nclass=bg-accent\nshortcut=return\nclose=false\n'
}

# Prints the first page: a row for each server, with its count of spots or why it can't be read, then Add a server….
# It browses every server at once, so the page waits for the slowest one alone.
servers_page() {
  printf 'frame=\n\nbutton=remove\ntitle=Remove\nshortcut=cmd+backspace\nscope=item\nconfirm=Removing the server and your remote spots on it.\nclose=false\n'
  browsed=$(mktemp -d)
  kept > "$browsed/servers"
  at=0
  while read -r server; do
    at=$((at + 1))
    { openspot spot browse "$server" > "$browsed/$at" 2>&1; echo $? > "$browsed/$at.code"; } &
  done < "$browsed/servers"
  wait
  at=0
  while read -r server; do
    at=$((at + 1))
    if [ "$(cat "$browsed/$at.code")" = 0 ]; then
      count=$(grep -c '^item=' "$browsed/$at")
      [ "$count" = 1 ] && words="1 spot" || words="$count spots"
      openspot_item "$server" "$server" "$words" server.rack
    else
      openspot_item "$server" "$server" "$(cat "$browsed/$at")" exclamationmark.triangle
    fi
    openspot_kv action "route push $server"
  done < "$browsed/servers"
  openspot_item add "Add a server…" "" plus
  rm -rf "$browsed"
  printf 'action=route push add\n'
}

# Prints the second page: the spots of the server $1, each with how many remote spots you added of it, or why the server can't be read.
server_page() {
  printf 'frame=\n'
  if ! listed=$(openspot spot browse "$1" 2>&1); then
    openspot_kv title "$(host "$1")"
    openspot_item "$1" "$(host "$1")" "$listed" exclamationmark.triangle
    return 0
  fi
  openspot_kv title "$(printf '%s\n' "$listed" | openspot_rows title | head -1)"
  yours=$(mine)
  printf '%s\n' "$listed" | openspot_rows item title detail icon | awk -F'\t' '$1 != ""' | while IFS="$(printf '\t')" read -r spot title detail icon; do
    added=$(printf '%s\n' "$yours" | awk -F'\t' -v spot="$spot" '$1 == spot' | grep -c .)
    [ "$added" = 0 ] || detail="${detail:+$detail · }$added added"
    openspot_item "$spot" "$title" "$detail" "${icon:-globe}"
    openspot_kv action "route push $spot"
  done
}

# Prints the third page: what the spot $1 is, where it runs, your remote spots of it, then the name and the settings of the one that Create adds.
spot_page() {
  host=$(host "$1")
  if ! browsed=$(openspot spot browse "$1" 2>&1); then
    printf 'frame=\n'
    openspot_item "$1" "${1##*/}" "$browsed" exclamationmark.triangle
    return 0
  fi
  spot=$(printf '%s\n' "$browsed" | openspot_rows title detail | head -1)
  title=$(printf '%s' "$spot" | cut -f1)
  detail=$(printf '%s' "$spot" | cut -f2)
  yours=$(mine | awk -F'\t' -v spot="$1" '$1 == spot { print $2 }' | paste -sd, - | sed 's/,/, /g')
  printf 'frame=\nclass=gap-inner\n'
  openspot_kv title "$title"
  printf '\n'
  openspot_words about "${detail:-A spot on $host}" "Runs on $host. Each word you give it, with what you type or pick, goes there."
  if [ -n "$yours" ]; then
    printf '\n'
    openspot_words yours "Yours" "$yours"
  fi
  printf '\nfield=name\ntitle=Name\n'
  openspot_kv value "$title"
  printf '%s\n' "$browsed" | awk 'BEGIN { RS = "" } !/^item=/ { print "\n" $0 }'
  printf '\nbox=foot\nclass=card:hidden gap-inner pt-4\n\nbutton=create\nparent=foot\nclass=bg-accent\ntitle=Create\nshortcut=cmd+return\nclose=false\n'
}

move_kept
case "$1" in
  show)
    route=$(value openspot.route)
    case "$route" in
      add)
        printf 'form=connect\ntitle=Add a server\nwait=Connecting\n\n'
        printf 'field=server\ntitle=Address\nplaceholder=example.com\nrequired=true\n\n'
        printf 'field=authorize\ntitle=Authorize as you\ntype=bool\nvalue=false\n'
        ;;
      "") if [ -n "$(kept)" ]; then servers_page; else guide_page; fi ;;
      */spots/*) spot_page "$route" ;;
      *) server_page "$route" ;;
    esac
    ;;
  add) openspot route push add ;;
  connect)
    if ! listed=$(openspot spot browse "$(value server)" 2>&1); then
      openspot_kv error "$listed"
      exit 0
    fi
    server=$(printf '%s\n' "$listed" | openspot_rows title | head -1)
    if [ "$(value authorize)" = true ]; then openspot server add "$server" --authorize; else openspot server add "$server"; fi > /dev/null
    openspot route push "$server" --replace
    ;;
  remove)
    [ "$(value openspot.item)" != add ] || exit 0
    host=$(value openspot.item)
    openspot spot list | openspot_rows item remote | while IFS="$(printf '\t')" read -r id remote; do
      [ -z "$remote" ] || [ "$(host "$remote")" != "$host" ] || openspot spot remove "$id"
    done
    openspot server remove "$host" > /dev/null
    ;;
  create)
    openspot spot add "$(value openspot.route)" --name "$(value name)" --yes > /dev/null || exit 1
    id=$(openspot spot list | openspot_rows item remote title | awk -F'\t' -v spot="$(value openspot.route)" -v name="$(value name)" '$2 == spot && $3 == name { print $1; exit }')
    openspot_input | sed -n 's/^input\.setting\.\([^=]*\)=.*/\1/p' | while read -r key; do
      kept=$(value "input.setting.$key")
      [ -z "$kept" ] || openspot setting set --spot "$id" "$key" "$kept"
    done
    openspot route close
    openspot panel top "$id" --select
    ;;
esac
