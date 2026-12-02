#!/bin/sh
. "$OPENSPOT_SH"

# Prints a --hide flag for each calendar and list that the person hides in the calendars setting.
hides() { for id in $(value setting.calendars); do printf -- '--hide %s ' "$id"; done; }

# Turns each calendar or list of the ids on or off, and keeps the ids of the hidden ones in the calendars setting.
toggle() {
  for id in "$@"; do
    next=""
    found=""
    for each in $hidden; do
      if [ "$each" = "$id" ]; then found=1; else next="$next $each"; fi
    done
    [ -n "$found" ] || next="$next $id"
    hidden=${next# }
  done
  if [ -n "$hidden" ]; then
    openspot setting set calendars "$hidden" </dev/null
  else
    openspot setting set calendars </dev/null
  fi
}

# Prints the form that picks the calendars and lists that Agenda shows, with a checkmark on each shown one.
calendars_form() {
  calendars=$(openspot calendar calendars </dev/null) || { printf '%s\n' "$calendars"; exit 1; }
  lists=$(openspot reminders lists </dev/null) || { printf '%s\n' "$lists"; exit 1; }
  printf 'frame=\ntype=form\ntitle=Calendars\nclass=gap-part\n\nchoice=calendars\ntitle=Calendars\ntype=multiple\n'
  { printf '%s\n' "$calendars" | sed 's/^item=/item=calendar /'; printf '\n'; printf '%s\n' "$lists" | sed 's/^item=/item=list.bullet /'; } |
    awk -v hidden=" $hidden " 'BEGIN { RS = ""; FS = "\n" }
      /^item=/ {
        split(substr($1, 6), head, " ")
        title = ""; account = ""
        for (i = 2; i <= NF; i++) {
          if ($i ~ /^title=/) title = substr($i, 7)
          if ($i ~ /^detail=/) account = substr($i, 8)
        }
        options = options sprintf("\noption=%s\ntitle=%s · %s\nicon=%s\n", head[2], title, account, head[1])
        if (!index(hidden, " " head[2] " ")) printf "value=%s\n", head[2]
      }
      END { printf "%s", options }'
}

events() { openspot calendar events --days 2 $(hides) </dev/null; }
reminders() { openspot reminders due --days 2 $(hides) </dev/null; }

# Prints one key of the first block of the text.
field() { printf '%s\n' "$2" | sed -n "s/^$1=//p" | head -n 1; }

# Seconds since 1970 of an ISO 8601 time, such as 2026-11-10T09:30:00+01:00.
epoch() { date -j -f '%Y-%m-%dT%H:%M:%S%z' "$(printf '%s' "$1" | sed 's/:\([0-9][0-9]\)$/\1/')" +%s 2>/dev/null; }

# Prints the next event that has a time, or nothing.
next_event() { printf '%s\n' "$events" | awk 'BEGIN { RS = "" } /\nallday=true/ { next } /^item=/ { print; exit }'; }

# Prints the card: on the wide and strip cards the next event in large type, in the colour of its calendar, and its time
# alone on the small card. The strip card adds Join while the event's call is on or starts within 10 minutes. The square
# and large cards show the day.
card() {
  next=$(next_event)
  join=""
  if [ "$events" = status=unasked ]; then
    value=Allow
    time=Allow
    title='Show your calendar here'
  elif [ -z "$next" ]; then
    value=Free
    time=Free
    title='Nothing on today or tomorrow'
  else
    title=$(field title "$next")
    start=$(epoch "$(field start "$next")")
    left=$(( (start - $(date +%s)) / 60 ))
    time=$(date -r "$start" +%H:%M)
    value=$time
    if [ "$(field tone "$next")" = on ]; then
      value=Now
      time=Now
    elif [ "$left" -lt 60 ]; then
      value="in $left min"
    elif [ "$(date -r "$start" +%F)" != "$(date +%F)" ]; then
      title="$title · tomorrow"
    fi
    if [ -n "$(field meeting "$next")" ] && { [ "$value" = Now ] || [ "$left" -le 10 ]; }; then join=1; fi
  fi
  printf 'frame=\nclass=gap-part\nrecents=false\nvalue=next\n\nitems=items\nclass=card:hidden\n\n'
  printf 'box=head\nclass=hidden bar:flex wide:flex strip:flex flex-row gap-part grow\n\n'
  color=$(field color "$next")
  printf 'number=next\nparent=head\nclass=grow\nvalue=%s\ntitle=%s\ncolor=%s\n\n' "$value" "$title" "$color"
  [ -z "$join" ] || printf 'button=join-now\nparent=head\nclass=hidden strip:flex\ntitle=Join\n\n'
  printf 'number=at\nclass=hidden small:flex grow\nvalue=%s\ntitle=%s\n\n' "$time" "$title"
  day
}

# Prints the day of the square and large cards, as the Calendar widget of macOS draws it: the weekday and the date over
# the first event or reminder, and on the large card the rest beside them, in the order of their time. Each event is a
# block tinted in the colour of its calendar, events that overlap fold into one block with a bar for each, and each open
# reminder of today has a tick in the colour of its list.
day() {
  printf 'box=day\nclass=hidden square:flex large:flex large:grid large:grid-cols-2 gap-group grow\n\n'
  printf 'box=today\nparent=day\nclass=gap-1 overflow-hidden\n\n'
  printf 'text=weekday\nparent=today\ntitle=%s\ncolor=#FF3B30\nclass=uppercase font-detail font-bold\n\n' "$(date +%A)"
  printf 'text=date\nparent=today\ntitle=%s\nclass=font-metric\n\n' "$(date +%e | tr -d ' ')"
  printf 'box=later\nparent=day\nclass=hidden large:flex gap-1 overflow-hidden\n\n'
  printf '%s\n\n%s\n' "$events" "$reminders" | awk -v today="$(date +%F)" '
    BEGIN { RS = ""; FS = "\n" }
    /^item=(event|reminder):/ {
      split("", key)
      for (i = 2; i <= NF; i++) { at = index($i, "="); key[substr($i, 1, at - 1)] = substr($i, at + 1) }
      title = key["title"]; gsub(/\t/, " ", title)
      if ($1 ~ /^item=event:/) {
        if (substr(key["start"], 1, 10) > today) next
        place = key["location"]
        if (key["meeting"] != "") { place = key["meeting"]; sub(/^[a-z]+:\/\//, "", place); sub(/\/.*/, "", place) }
        if (key["allday"] == "true") printf "%sT00:00:00\ta\t%s\t%s\t%s\t\t%s\t\n", today, substr($1, 6), title, key["color"], place
        else printf "%s\te\t%s\t%s\t%s\t%s\t%s\t%s\n", key["start"], substr($1, 6), title, key["color"], key["end"], place, (key["meeting"] != "" ? "video" : "mappin")
      } else {
        if (key["done"] == "true" || substr(key["due"], 1, 10) > today) next
        when = key["due"]
        if (when == "" || substr(when, 1, 10) < today) when = today "T00:00:00"
        due = key["detail"]; sub(/ · .*/, "", due)
        printf "%s\tr\t%s\t%s\t%s\t\t\t%s\n", when, substr($1, 15), title, key["color"], due
      }
    }' | sort | awk -v unasked="$([ "$events" = status=unasked ] && echo 1)" '
    BEGIN { FS = "\t" }
    function hm(time) { return substr(time, 12, 5) }
    function color(hex) { return hex == "" ? "" : "color=" hex "\n" }
    function head(classes, tint) {
      count++
      id = "b" count
      printf "box=%s\nparent=%s\nclass=flex-row shrink-0 gap-1.5 p-1.5 rounded-inner %s\n%s\n", id, (count == 1 ? "today" : "later"), classes, tint
    }
    function flush() {
      if (held == 0) return
      if (held == 1) {
        head("bg-current/15", color(colors[1]))
        printf "box=%s-bar\nparent=%s\nclass=w-1 self-stretch rounded-full bg-current\n\n", id, id
        printf "box=%s-words\nparent=%s\nclass=grow\n\n", id, id
        printf "text=%s-title\nparent=%s-words\ntitle=%s\nclass=font-semibold truncate\n\n", id, id, titles[1]
        if (places[1] != "") printf "text=%s-at\nparent=%s-words\nicon=%s\ndetail=%s\nclass=truncate\n\n", id, id, icons[1], places[1]
        printf "text=%s-time\nparent=%s-words\ndetail=%s–%s\nclass=tabular-nums\n\n", id, id, hm(starts[1]), hm(ends[1])
      } else {
        head("", "")
        printf "box=%s-bars\nparent=%s\nclass=flex-row gap-0.5 self-stretch\n\n", id, id
        for (j = 1; j <= held; j++) printf "box=%s-bar%d\nparent=%s-bars\nclass=w-1 self-stretch rounded-full bg-current\n%s\n", id, j, id, color(colors[j])
        printf "box=%s-words\nparent=%s\nclass=grow\n\n", id, id
        printf "text=%s-title\nparent=%s-words\ntitle=%d Events\nclass=font-semibold\n\n", id, id, held
        for (j = 1; j <= held; j++) printf "text=%s-e%d\nparent=%s-words\ntitle=%s\nclass=truncate\n%s\n", id, j, id, titles[j], color(colors[j])
        printf "text=%s-time\nparent=%s-words\ndetail=%s\nclass=tabular-nums\n\n", id, id, hm(starts[1])
      }
      held = 0
    }
    $2 == "e" && held > 0 && $1 < until {
      held++; titles[held] = $4; colors[held] = $5; starts[held] = $1
      if ($6 > until) until = $6
      next
    }
    { flush() }
    $2 == "e" { held = 1; titles[1] = $4; colors[1] = $5; starts[1] = $1; ends[1] = $6; places[1] = $7; icons[1] = $8; until = $6; next }
    $2 == "a" {
      head("bg-current/15", color($5))
      printf "box=%s-bar\nparent=%s\nclass=w-1 self-stretch rounded-full bg-current\n\n", id, id
      printf "text=%s-title\nparent=%s\ntitle=%s\ndetail=All day\nclass=grow truncate font-semibold\n\n", id, id, $4
      next
    }
    $2 == "r" {
      head("bg-tile", "")
      printf "switch=%s\nparent=%s\nclass=grow\ntype=tick\ntitle=%s\ndetail=%s\nvalue=false\n%s\n", $3, id, $4, $8, color($5)
    }
    END {
      flush()
      if (count == 0) printf "text=free\nparent=today\ndetail=%s\n\n", unasked ? "Allow Calendar to show your day" : "Nothing else today"
    }'
}

# Prints the items of the sheet: the events and the reminders, each with the actions that fit it. With texts,
# such as the typed text and each other form of it, it keeps the items whose title or detail holds any of them.
rows() {
  printf '%s\n\n%s\n' "$events" "$reminders" | TEXTS=$(printf '%s\n' "$@") awk '
    BEGIN { RS = ""; FS = "\n"; count = split(tolower(ENVIRON["TEXTS"]), texts, "\n") }
    /^item=(event|reminder):/ {
      title = ""; detail = ""; meeting = 0
      for (i = 1; i <= NF; i++) {
        if ($i ~ /^title=/) title = substr($i, 7)
        if ($i ~ /^detail=/) detail = substr($i, 8)
        if ($i ~ /^meeting=/) meeting = 1
      }
      shown = tolower(title " " detail)
      found = count == 0
      for (t = 1; t <= count; t++) if (texts[t] != "" && index(shown, texts[t])) found = 1
      if (!found) next
      print $1
      print "parent=items"
      for (i = 2; i <= NF; i++) print $i
      if ($1 ~ /^item=reminder:/) print "hides=join"
      else { print "hides=tick"; if (!meeting) print "hides=join" }
      print ""
    }'
}

# Prints an item that adds what the person typed, with what the words will make as its detail.
adding() {
  made=$(openspot "$1" add --dry-run "$2" </dev/null 2>/dev/null) || return 0
  [ "$made" != status=unasked ] || return 0
  printf 'item=add-%s\nparent=items\ntitle=%s\ndetail=%s · %s\nicon=plus.circle\nhides=join\nhides=tick\n' "$3" "$4" "$(field title "$made")" "$(field detail "$made")"
  openspot_kv words "$2"
  echo
}

# Asks macOS for leave with a call outside a read. When the person said no, Openspot shows the link to the fix.
allow() {
  openspot "$@" </dev/null >/dev/null || exit 1
}

case "$1" in
  show | sheet.text | calendar.change | reminders.change)
    events=$(events) || { printf '%s\n' "$events"; exit 1; }
    reminders=$(reminders) || { printf '%s\n' "$reminders"; exit 1; }
    card
    printf 'button=press\nparent=items\ntitle=Open\n\nbutton=join\nparent=items\ntitle=Join call\nshortcut=cmd+j\n\n'
    printf 'button=tick\nparent=items\ntitle=Mark as done\nshortcut=cmd+shift+c\nclose=false\n\nbutton=calendars\nparent=items\ntitle=Choose calendars\nscope=spot\nclose=false\n\n'
    typed=$(value value)
    if [ -n "$typed" ]; then
      adding reminders "$typed" reminder 'Add reminder'
      adding calendar "$typed" event 'Add event'
    fi
    [ "$events" != status=unasked ] || printf 'item=allow-calendar\nparent=items\ntitle=Allow Calendar\ndetail=Show your events here\nicon=calendar\nhides=join\nhides=tick\n\n'
    [ "$reminders" != status=unasked ] || printf 'item=allow-reminders\nparent=items\ntitle=Allow Reminders\ndetail=Show and tick your reminders here\nicon=checklist\nhides=join\nhides=tick\n\n'
    rows "$typed" "$(value alt)"
    ;;
  press)
    picked=$(value item)
    case "$picked" in
      allow-calendar) allow calendar events ;;
      allow-reminders) allow reminders due ;;
      add-reminder | add-event)
        noun=reminders
        [ "$picked" = add-event ] && noun=calendar
        added=$(openspot "$noun" add "$(value item.words)" </dev/null) || { printf '%s\n' "$added"; exit 1; }
        openspot toast "Added $(field title "$added")."
        ;;
      reminder:*) openspot reminders show "$picked" </dev/null ;;
      *) openspot calendar show "$picked" </dev/null ;;
    esac
    ;;
  calendars)
    hidden=$(value setting.calendars)
    picked=$(value input.calendars)
    [ -z "$picked" ] || toggle $picked
    calendars_form
    ;;
  tick)
    state=$(value item.done)
    to=true
    [ "$state" = true ] && to=false
    openspot reminders done "$(value item)" "$to" </dev/null
    ;;
  join-now)
    events=$(events) || exit 1
    link=$(field meeting "$(next_event)")
    [ -n "$link" ] || { echo 'The next event has no call link.' >&2; exit 1; }
    open "$link"
    ;;
  join)
    link=$(value item.meeting)
    [ -n "$link" ] || { echo 'This event has no call link.' >&2; exit 1; }
    open "$link"
    ;;
  *)
    ticked=$(value value)
    case "$ticked" in
      true | false) openspot reminders done "reminder:$1" "$ticked" </dev/null ;;
    esac
    ;;
esac
