#!/bin/sh
. "$OPENSPOT_SH"
picked=$(value setting.file)
file=${picked:-$OPENSPOT_DATA/notes.md}
order=$(value setting.order)
known=$OPENSPOT_DATA/known
copies=$OPENSPOT_DATA/copies
today=${NOTES_TODAY:-$(date +%F)}
day='^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'

# Stops when the picked file can't be read, so that a disk that is away never looks like an empty file.
check() {
  [ -z "$picked" ] || { [ -f "$file" ] && [ -r "$file" ]; } && return 0
  printf 'error=Your notes are not at %s. Choose the file again in Settings.\n' "$(openspot_tilde "$file")"
  exit 1
}

stamp() {
  /usr/bin/cksum | tr ' ' -
}

# Holds the file until the script ends, so that two writes keep their order and no one reads half a write.
hold() {
  mkdir -p "$OPENSPOT_DATA"
  exec 9> "$OPENSPOT_DATA/lock"
  /usr/bin/lockf 9
}

# Prints the file with a heading for today, which the file itself gets with the first words under it.
page() {
  if [ ! -s "$file" ]; then
    printf '## %s\n\n' "$today"
  elif grep -q "^## $today" "$file"; then
    cat "$file"
  elif [ "$order" = "At the bottom" ]; then
    awk '{ print } END { if ($0 != "") print "" }' "$file"
    printf '## %s\n\n' "$today"
  else
    awk -v head="## $today" -v day="$day" '
      !done && $0 ~ day { print head "\n\n"; done = 1 }
      { if (done) print; else { line[++n] = $0; print } }
      END { if (!done) print (n && line[n] != "" ? "\n" : "") head "\n" }
    ' "$file"
  fi
}

# Prints the words of a day from stdin, with no empty lines around them.
section() {
  awk -v head="## $1" -v day="$day" '
    $0 ~ day { inside = index($0, head) == 1; next }
    inside && ($0 != "" || n) { line[++n] = $0; if ($0 != "") last = n }
    END { for (i = 1; i <= last; i++) print line[i] }
  '
}

# Prints the line of the text on stdin where today's next words go.
line() {
  awk -v head="## $today" -v day="$day" '
    $0 ~ day { inside = index($0, head) == 1; if (inside) { at = NR; last = NR + 2 }; next }
    inside && $0 != "" { last = NR }
    END { print last }
  '
}

# Prints the end of the text on stdin where the newest day is, in whole lines, as much as a peek draws.
newest() {
  if [ "$order" = "At the bottom" ]; then
    awk '{ line[NR] = $0 } END { for (from = NR; from > 1 && size + length(line[from]) < 15000; from--) size += length(line[from]) + 1; for (i = from; i <= NR; i++) print line[i] }'
  else
    awk '{ size += length($0) + 1; if (size > 16000) exit; print }'
  fi
}

# Adds the words of LINE under the last words of today in the text on stdin.
noted() {
  LINE=$1 awk -v head="## $today" -v day="$day" '
    { line[NR] = $0 }
    $0 ~ day { inside = index($0, head) == 1; if (inside) at = last = NR; next }
    inside && $0 != "" { last = NR }
    END {
      for (i = 1; i <= last; i++) print line[i]
      if (last == at) print ""
      print ENVIRON["LINE"]
      for (i = last + (last == at && line[last + 1] == "" ? 2 : 1); i <= NR; i++) print line[i]
    }
  '
}

# Keeps a copy of the file as it is now, beside the 13 copies before it.
copy() {
  [ -s "$file" ] || return 0
  mkdir -p "$copies" && cp "$file" "$copies/$1.md" || return 1
  ls -1r "$copies" | tail -n +15 | while IFS= read -r old; do rm -f "$copies/$old"; done
}

# Writes stdin over the file in place, so that the file a person picked stays the same file. A stop waits for the end.
keep() {
  [ -f "$copies/$today.md" ] || copy "$today" || return 1
  trap '' TERM
  cat > "$OPENSPOT_DATA/next" && cat "$OPENSPOT_DATA/next" > "$file"
}

# Writes the typed text. When the file is not as this sheet showed it, keeps a copy of it first.
write() {
  typed=$(value openspot.value; printf x)
  typed=${typed%x}
  hold || exit 1
  now=$([ ! -f "$file" ] || stamp < "$file")
  if [ -n "$now" ] && ! grep -qxF -- "$now" "$known" 2>/dev/null; then
    copy "$today-$(date +%H%M%S)" || exit 1
    openspot notify "Your notes changed outside this sheet. Show Copies has that version."
  fi
  printf '%s\n%s\n' "$now" "$(printf '%s' "$typed" | stamp)" > "$known"
  printf '%s' "$typed" | keep
}

add() {
  hold || exit 1
  page | noted "$1" > "$OPENSPOT_DATA/added" && keep < "$OPENSPOT_DATA/added" || exit 1
  openspot notify "Added to today."
}

# Prints the sheet with the whole file, its peek, and the last lines of today for the card.
show() {
  hold
  text=$(page; printf x)
  text=${text%x}
  # After a change, the sheet keeps the typed text, so only a sheet that opens takes the file as it is.
  if openspot_has input.openspot.event || ! openspot_has input.notes; then
    [ ! -f "$file" ] || stamp < "$file" > "$known"
  fi
  words=$(printf '%s' "$text" | section "$today")
  open=$(printf '%s\n' "$words" | grep -c '^ *[-*+] \[ \]')
  printf 'frame=\nclass=gap-inner\n'
  case $open in
    0) ;;
    1) printf 'detail=1 open task today\n' ;;
    *) printf 'detail=%s open tasks today\n' "$open" ;;
  esac
  printf '\nfield=notes\nvariant=multiline\naction=write\nclass=card:hidden\nplaceholder=Write anything\ncaret=%s\n' "$(printf '%s' "$text" | line)"
  openspot_kv value "$text"
  printf '\nbox=preview\nrole=peek\nparent=notes\n\ntext=formatted\nparent=preview\nvariant=markdown\n'
  openspot_kv value "$(printf '%s' "$text" | newest)"
  printf '\ntext=today\nvariant=markdown\nclass=hidden large:flex\n'
  openspot_kv value "$(printf '%s\n' "${words:-Nothing yet today}" | grep . | tail -n 5)"
}

# Prints one day, formatted, for a line that the search found.
show_day() {
  printf 'frame=\nclass=gap-inner overflow-y-auto\n\ntext=day\nvariant=markdown\n'
  openspot_kv value "$(section "$1" < "$file")"
}

search() {
  query=$(value openspot.query)
  [ "${#query}" -ge 3 ] && [ -s "$file" ] || return 0
  QUERY=$query awk -v day="$day" -v last="$([ "$order" != "At the bottom" ] || echo 1)" '
    BEGIN { query = tolower(ENVIRON["QUERY"]) }
    $0 ~ day { at = substr($0, 4, 10); next }
    at != "" && index(tolower($0), query) {
      if (!last && n == 5) exit
      words = $0
      sub(/^ *([-*+] (\[[ xX]\] )?|[0-9]+\. |#+ |> )/, "", words)
      gsub(/\t/, " ", words)
      found[++n] = NR "\t" words "\t" at
    }
    END { if (last) for (i = n; i > 0 && i > n - 5; i--) print found[i]; else for (i = 1; i <= n; i++) print found[i] }
  ' "$file" | while IFS='	' read -r line words at; do
    openspot_item "line-$line" "$words" "$at" text.page "action=route push $at --title $at" close=false
  done
}

case "$1" in
  write | add | command | open | show | search) check ;;
esac

case "$1" in
  show)
    route=$(value openspot.route)
    if [ -n "$route" ]; then show_day "$route"; else show; fi
    ;;
  write) write ;;
  add)
    words=$(value text)
    if [ -n "$words" ]; then
      add "$words"
    else
      printf 'form=add\ntitle=Add a Note\n\nfield=text\ntitle=Note\nplaceholder=What to note\nrequired=true\n'
    fi
    ;;
  command)
    words=$(value openspot.text)
    if [ -n "$words" ]; then add "$words"; else show; fi
    ;;
  search) search ;;
  open)
    [ -f "$file" ] || page | keep
    open "$file"
    ;;
  copies)
    mkdir -p "$copies"
    open "$copies"
    ;;
esac
