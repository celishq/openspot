#!/bin/sh
. "$OPENSPOT_SH"
picked=$(value setting.file)
own=$OPENSPOT_DATA/notes.md
file=${picked:-$own}
[ ! -d "$file" ] || file="${file%/}/One Big Text File.md"
editor=$(value setting.editor)
order=$(value setting.order)
copies=$OPENSPOT_DATA/copies
today=${NOTES_TODAY:-$(date +%F)}
day='^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'

# Stops when the picked file can't be read, so that a disk that is away never looks like an empty file.
check() {
  [ -z "$picked" ] || { [ -d "$picked" ] && [ ! -e "$file" ]; } || { [ -f "$file" ] && [ -r "$file" ]; } && return 0
  printf 'error=Your notes are not at %s. Choose the file again in Settings.\n' "$(openspot_tilde "$file")"
  exit 1
}

# Makes the file when there is none. In a picked folder it starts with the notes kept so far, which move there.
start() {
  [ ! -f "$file" ] || return 0
  if [ -d "$picked" ] && [ -s "$own" ]; then
    cp "$own" "$file" && rm "$own" && return 0
    rm -f "$file"
    return 1
  fi
  : > "$file"
}

# Holds the file until the script ends, so that two writes keep their order and no one reads half a write.
hold() {
  mkdir -p "$OPENSPOT_DATA"
  exec 9> "$OPENSPOT_DATA/lock"
  /usr/bin/lockf 9
}

# Prints the file with a heading for today, and without the heading of a day that got no words.
page() {
  awk -v head="## $today" -v day="$day" -v last="$([ "$order" != "At the bottom" ] || echo 1)" '
    function flush() {
      if (at && !words && line[at] != head) { n = at - 1; while (last && n && line[n] == "") n-- }
      at = 0
    }
    $0 ~ day { flush(); if (!first) first = n + 1; at = n + 1; words = 0 }
    !($0 ~ day) && $0 != "" { words = 1 }
    { line[++n] = $0; if ($0 == head) has = 1 }
    END {
      flush()
      if (!first || first > n) first = n + 1
      if (has) { for (i = 1; i <= n; i++) print line[i]; exit }
      if (last) first = n + 1
      for (i = 1; i < first; i++) print line[i]
      if (first > 1 && line[first - 1] != "") print ""
      print head "\n"
      if (first <= n) print ""
      for (i = first; i <= n; i++) print line[i]
    }
  ' "$1"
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
    LC_ALL=C awk '{ line[NR] = $0 } END { for (from = NR; from > 1 && size + length(line[from]) < 15000; from--) size += length(line[from]) + 1; for (i = from; i <= NR; i++) print line[i] }'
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
  ls -1r "$copies" | grep '\.md$' | tail -n +15 | while IFS= read -r old; do rm -f "$copies/$old"; done
}

# Writes stdin over the file in place, so that the file a person picked stays the same file. A stop waits for the end.
keep() {
  [ -f "$copies/$today.md" ] || copy "$today" || return 1
  trap '' TERM
  cat > "$OPENSPOT_DATA/next" && cat "$OPENSPOT_DATA/next" > "$file"
}

# Gives the file its heading for today as the sheet opens, before Openspot reads it.
begin() {
  start || exit 1
  ! grep -qxF "## $today" "$file" || return 0
  page "$file" > "$OPENSPOT_DATA/begun" && keep < "$OPENSPOT_DATA/begun"
}

add() {
  hold || exit 1
  start || exit 1
  page "$file" | noted "$1" > "$OPENSPOT_DATA/added" && keep < "$OPENSPOT_DATA/added" || exit 1
  openspot notify "Added to today."
}

# Prints the sheet, whose text field edits the file itself, its preview, and the last lines of today for the card.
show() {
  hold
  case ${1:-$(value openspot.event)} in openspot.sheet.open) begin ;; esac
  start || exit 1
  words=$(section "$today" < "$file")
  open=$(printf '%s\n' "$words" | grep -c '^ *[-*+] \[ \]')
  printf 'frame=\nclass=gap-inner\n'
  case $open in
    0) ;;
    1) printf 'detail=1 open task today\n' ;;
    *) printf 'detail=%s open tasks today\n' "$open" ;;
  esac
  printf '\nfield=notes\ntype=file\nvariant=multiline\naction=saved\nclass=card:hidden\nplaceholder=Write anything\ncaret=%s\n' "$(line < "$file")"
  openspot_kv value "$file"
  printf '\nbox=preview\nrole=peek\nparent=notes\n\ntext=formatted\nparent=preview\nvariant=markdown\n'
  openspot_kv value "$(newest < "$file")"
  if [ -n "$words" ]; then
    printf '\ntext=today\nvariant=markdown\nclass=hidden large:flex\n'
    openspot_kv value "$(printf '%s\n' "$words" | grep . | tail -n 5)"
  else
    printf '\nbox=today\nclass=hidden large:flex grow items-center justify-center gap-2\n\npicture=today-icon\nparent=today\nclass=size-6 text-secondary\nvalue=square.and.pencil\n\nbox=today-words\nparent=today\nclass=items-center\n\ntext=today-title\nparent=today-words\nclass=font-title\nvalue=Nothing yet today\n\ntext=today-detail\nparent=today-words\nclass=font-detail text-secondary\nvalue=Type /note to add a line\n'
  fi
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
  add | command | open | show | search) check ;;
esac

case "$1" in
  show)
    route=$(value openspot.route)
    if [ -n "$route" ]; then show_day "$route"; else show; fi
    ;;
  saved) ;;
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
    if [ -n "$words" ]; then add "$words"; else show openspot.sheet.open; fi
    ;;
  search) search ;;
  open)
    hold
    start || exit 1
    if [ -n "$editor" ]; then open -a "$editor" "$file"; else open "$file"; fi
    ;;
  copies)
    mkdir -p "$copies"
    open "$copies"
    ;;
esac
