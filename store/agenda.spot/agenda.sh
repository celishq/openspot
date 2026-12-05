#!/bin/sh
. "$OPENSPOT_SH"

# Prints the ids of the calendars and lists that Agenda hides: those of the calendars setting once the person picks, and
# until then each calendar that openspot marks hidden.
hidden_ids() {
  if [ -n "$picked" ]; then printf '%s' "$picked"; return 0; fi
  openspot calendar calendars </dev/null | awk 'BEGIN { RS = ""; FS = "\n" } /\nhidden=true(\n|$)/ { printf "%s ", substr($1, 6) }'
}

# Prints a --hide flag for each calendar and list of the calendars setting.
hides() { for id in $picked; do [ "$id" = none ] || printf -- '--hide %s ' "$id"; done; }

# Turns each calendar or list of the ids on or off, and keeps the ids of the hidden ones in the calendars setting, or
# none when the person shows them all.
toggle() {
  for id in "$@"; do
    next=""
    found=""
    for each in $hidden; do
      [ "$each" != none ] || continue
      if [ "$each" = "$id" ]; then found=1; else next="$next $each"; fi
    done
    [ -n "$found" ] || next="$next $id"
    hidden=${next# }
  done
  openspot setting set calendars "${hidden:-none}" </dev/null
}

# Prints the form that picks the calendars and lists that Agenda shows, with a checkmark on each shown one.
calendars_form() {
  calendars=$(openspot calendar calendars </dev/null) || { printf '%s\n' "$calendars"; exit 1; }
  lists=$(openspot reminders lists </dev/null) || { printf '%s\n' "$lists"; exit 1; }
  printf 'form=calendars\ntitle=Calendars\nclass=gap-inner\n\nfield=calendars\ntype=[choice]\ntitle=Calendars\n'
  { printf '%s\n' "$calendars" | sed 's/^item=/item=calendar /'; printf '\n'; printf '%s\n' "$lists" | sed 's/^item=/item=list.bullet /'; } |
    awk -v hidden=" $hidden " 'BEGIN { RS = ""; FS = "\n" }
      /^item=/ {
        split(substr($1, 6), head, " ")
        title = ""; account = ""
        for (i = 2; i <= NF; i++) {
          if ($i ~ /^title=/) title = substr($i, 7)
          if ($i ~ /^detail=/) account = substr($i, 8)
        }
        options = options sprintf("\noption=%s\nparent=calendars\ntitle=%s · %s\nicon=%s\n", head[2], title, account, head[1])
        if (!index(hidden, " " head[2] " ")) printf "value=%s\n", head[2]
      }
      END { printf "%s", options }'
}

events() { openspot calendar events --days 3 ${picked:+--all} $(hides) </dev/null; }
reminders() { openspot reminders due --days 3 $(hides) </dev/null; }

# Prints one key of the first block of the text.
field() { printf '%s\n' "$2" | sed -n "s/^$1=//p" | head -n 1; }

# Keeps today, the time of now and the two days after, so that the card and the list read the clock once.
clock() {
  set -- $(date '+%F %H:%M') $(date -v+1d '+%F %a') $(date -v+2d '+%F %A %a')
  today=$1 now=$2 next1=$3 short1=$4 next2=$5 name2=$6 short2=$7
}

# Prints a line for each event and reminder of the days, by day and time, with tabs between its day, its order, e or r,
# its id, its title, its colour, its time, the id of the event whose call it can join, its time span, done or nothing,
# and its whole block with \001 in place of each line end. An event that started before today and a late reminder sit
# on today, and a reminder with no date at its top. An event can join its call while it is on or starts within 10 minutes.
day() {
  printf '%s\n\n%s\n' "$events" "$reminders" | awk -v today="$today" -v now="$now" '
    BEGIN {
      RS = ""; FS = "\n"
      split(now, here, ":"); total = here[1] * 60 + here[2] + 10
      soon = total >= 1440 ? today "T23:59:59" : sprintf("%sT%02d:%02d:00", today, int(total / 60), total % 60)
    }
    function hm(time) { return substr(time, 12, 5) }
    /^item=(event|reminder):/ {
      split("", key)
      for (i = 2; i <= NF; i++) { at = index($i, "="); key[substr($i, 1, at - 1)] = substr($i, at + 1) }
      title = key["title"]; gsub(/\t/, " ", title)
      block = $0; gsub(/\t/, " ", block); gsub(/\ntone=/, "\ncolor=", block); gsub(/\n/, "\001", block)
      if ($1 ~ /^item=event:/) {
        day = substr(key["start"], 1, 10)
        if (day < today) day = today
        ends = substr(key["end"], 1, 10) == day
        if (key["allday"] == "true") { order = day "T00:00:00"; when = "All day"; span = when }
        else if (key["value"] == "true") { order = key["start"]; when = "Now"; span = ends ? "until " hm(key["end"]) : when }
        else { order = key["start"]; when = hm(key["start"]); span = ends ? when "–" hm(key["end"]) : when }
        joins = key["meeting"] != "" && (key["value"] == "true" || key["start"] <= soon)
        printf "%s\t%s\te\t%s\t%s\t%s\t%s\t%s\t%s\t\t%s\n", day, order, substr($1, 6), title, key["color"], when, (joins ? substr($1, 6) : ""), span, block
      } else {
        day = substr(key["due"], 1, 10)
        if (day == "" || day < today) { day = today; order = today "T00:00:01" } else order = key["due"]
        when = key["allday"] == "true" || key["due"] == "" ? "" : hm(key["due"])
        if (key["tone"] == "bad") when = "Late"
        printf "%s\t%s\tr\t%s\t%s\t%s\t%s\t\t%s\t%s\t%s\n", day, order, substr($1, 15), title, key["color"], when, when, (key["done"] == "true" ? "done" : ""), block
      }
    }' | sort -s -t "$(printf '\t')" -k1,2
}

# Prints the card. The menu bar shows the next event and its time. The small, wide and square cards show what is next:
# an event on now or within the hour, else the count of today's open reminders, else the next event, each with its title,
# and on the wide and square cards its time and a button that joins its call. The other cards list the rows.
card() {
  { read -r value; read -r title; read -r color; read -r said; read -r about; read -r meta; read -r joins; read -r shown; } <<NEXT
$(printf '%s\n' "$day" | awk -F '\t' -v today="$today" -v now="$now" -v next1="$next1" -v name2="$name2" -v unasked="$([ "$events" = status=unasked ] && echo 1)" '
  $3 == "e" && $7 != "All day" && !found { found = 1; day = substr($2, 1, 10); time = substr($2, 12, 5); title = $5; color = $6; on = $7 == "Now"; span = $9; joins = $8; event = $4 }
  $3 == "r" && $1 == today && $10 != "done" { if (!tasks++) { task = $5; due = $7; reminder = $4 } }
  END {
    if (unasked) { print "Allow\nShow your calendar here\n\nAllow\nShow your calendar here\n\n\n"; exit }
    value = time; named = title
    split(time, at, ":"); split(now, here, ":")
    left = at[1] * 60 + at[2] - here[1] * 60 - here[2] + (day == next1 ? 1440 : day > next1 ? 2880 : 0)
    if (!found) { value = "Free"; named = "Nothing on today or tomorrow" }
    else if (on || left <= 0) value = "Now"
    else if (left < 60) value = "in " left " min"
    else if (day == next1) named = title " · tomorrow"
    else if (day > next1) named = title " · " name2
    if (span ~ /–/) { sub(/^.*–/, "", span); span = "until " span }
    if (found && (on || left < 60)) { said = value; about = title; meta = span; shown = event }
    else if (tasks) { said = tasks (tasks == 1 ? " task" : " tasks"); about = task; meta = due; joins = ""; shown = reminder }
    else if (found && day == today) { said = time; about = title; meta = span; shown = event }
    else { said = "Free"; about = found ? "Nothing else today" : "Nothing on today or tomorrow"; meta = found ? (day == next1 ? "Tomorrow" : name2) " " time : ""; joins = "" }
    if (meta == said) meta = ""
    printf "%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n", value, named, color, said, about, meta, joins, shown
  }')
NEXT
  printf 'frame=\nclass=gap-inner\n\nbox=items\nrole=list\nrecents=false\nclass=card:hidden\n\n'
  printf 'box=head\nclass=hidden menubar:flex flex-row gap-inner grow\n\n'
  printf 'number=next\nparent=head\nclass=grow\nvalue=%s\ntitle=%s\ncolor=%s\n\n' "$value" "$title" "$color"
  printf 'box=sum\nclass=hidden small:flex wide:flex square:flex small:grow wide:grow flex-row items-center gap-inner\n\n'
  printf 'number=at\nparent=sum\nclass=grow text-center wide:hidden square:hidden\nvalue=%s\ntitle=%s\n\n' "${said#in }" "$about"
  printf 'number=at-more\nparent=sum\nclass=hidden wide:flex square:flex grow\nvalue=%s\ntitle=%s%s\n\n' "$said" "$about" "${meta:+ · $meta}"
  [ -z "$joins" ] || printf 'button=at-join:%s\nparent=sum\nicon=video\ntitle=Join\nclass=hidden wide:flex square:flex shrink-0\n\n' "$joins"
  list
}

# Prints the list of the strip, square and large cards: a row for each event and open reminder, today first and then the
# next days, whose rows name their day in their time. Each row holds a bar in the colour of its calendar or a ring in the
# colour of its list, its title and its time. On the strip and large cards, which are four cells wide, an event of a
# whole day says so, an event shows its span, and an event whose call is on or starts within 10 minutes has a button that
# joins it. The strip card shows the first 2 rows, the square card the first 3 under what is next, and the large card
# the first 5, so a size shows only whole rows.
list() {
  printf 'box=list\nclass=hidden strip:flex square:flex large:flex gap-0.5 grow\n\n'
  printf '%s' "$day" | awk -v today="$today" -v next1="$next1" -v short1="$short1" -v next2="$next2" -v short2="$short2" -v shown="$shown" \
      -v unasked="$([ "$events" = status=unasked ] && echo 1)" '
    BEGIN { FS = "\t"; slots = 5; label[next1] = short1; label[next2] = short2 }
    function start(kind) {
      rows++
      if ($4 != shown) square++
      printf "%s=row%d\nparent=list\nclass=hidden %s%s%s h-4 shrink-0", kind, rows, (rows <= 2 ? "strip:flex " : ""), ($4 != shown && square <= 3 ? "square:flex " : ""), "large:flex"
    }
    function dated(time) { return $1 == today ? time : time == "All day" || time == "" ? label[$1] : label[$1] " " time }
    rows >= slots || $10 == "done" { next }
    {
      when = dated($7); span = dated($9)
      start("box")
      printf " flex-row items-center gap-2\n\n"
      if ($3 == "e") {
        printf "box=row%d-mark\nparent=row%d\nclass=w-3 shrink-0 self-stretch items-center\n\n", rows, rows
        if ($6 == "") printf "box=row%d-bar\nparent=row%d-mark\nclass=w-1 grow rounded-full bg-current\n\n", rows, rows
        else printf "picture=row%d-bar\nparent=row%d-mark\nclass=w-1 grow rounded-full\nvalue=%s\n\n", rows, rows, $6
        printf "text=row%d-title\nparent=row%d\nvalue=%s\nclass=grow truncate\n\n", rows, rows, $5
      } else {
        printf "field=%s\ntype=bool\nparent=row%d\nclass=grow\nvariant=tick\ntitle=%s\nvalue=false\n\n", $4, rows, $5
      }
      look = $7 == "Now" ? "font-semibold bg-bad rounded-full px-1.5" : $7 == "Late" ? "text-bad" : "text-secondary"
      if ($8 != "") printf "button=join:%s\nparent=row%d\nicon=video\nclass=hidden strip:flex large:flex shrink-0 rounded-full\n\n", $8, rows
      if (when != "") printf "text=row%d-time\nparent=row%d\nvalue=%s\nclass=shrink-0 font-detail tabular-nums %s%s\n\n", rows, rows, when, look, ($7 == "All day" && $1 == today ? " hidden strip:flex large:flex" : span != when ? " strip:hidden large:hidden" : "")
      if (span != when) printf "text=row%d-span\nparent=row%d\nvalue=%s\nclass=hidden strip:flex large:flex shrink-0 font-detail tabular-nums %s\n\n", rows, rows, span, look
    }
    END {
      if (rows == 0) printf "text=row1\nparent=list\nclass=font-detail font-semibold text-secondary\nvalue=%s\n\n", (unasked ? "Allow Calendar to show your day" : "Nothing on these days")
    }'
}

# Prints the items of the sheet in the order of the day, each with the actions that fit it. With texts, such as the
# typed text and each other form of it, it keeps the items whose title or detail holds any of them.
rows() {
  printf '%s' "$day" | TEXTS=$(printf '%s\n' "$@") awk -F '\t' '
    BEGIN { count = split(tolower(ENVIRON["TEXTS"]), texts, "\n") }
    {
      n = split($11, line, "\001"); detail = ""; meeting = 0
      for (i = 2; i <= n; i++) {
        if (line[i] ~ /^detail=/) detail = substr(line[i], 8)
        if (line[i] ~ /^meeting=/) meeting = 1
      }
      shown = tolower($5 " " detail)
      found = count == 0
      for (t = 1; t <= count; t++) if (texts[t] != "" && index(shown, texts[t])) found = 1
      if (!found) next
      row = line[1] "\001parent=items"
      for (i = 2; i <= n; i++) if (line[i] !~ /^(allday|start|end|due|value)=/) row = row "\001" (line[i] ~ /^(meeting|done)=/ ? "data." : "") line[i] (line[i] ~ /^title=/ ? "\001data." line[i] : "")
      if ($3 == "r") row = row "\001hides=join\001" ($10 == "done" ? "hides=tick\001hides=snooze\001hides=move" : "hides=untick")
      else row = row "\001hides=tick\001hides=untick\001hides=snooze\001hides=move" (meeting ? "" : "\001hides=join")
      printf "%s\001\001\n", row
    }' | tr '\001' '\n'
}

# Prints an item that adds what the person typed, with what the words will make as its detail.
adding() {
  made=$(openspot "$1" add --dry-run "$2" </dev/null 2>/dev/null) || return 0
  [ "$made" != status=unasked ] || return 0
  printf 'item=add-%s\nparent=items\ntitle=%s\ndetail=%s · %s\nicon=plus.circle\nhides=join\nhides=tick\nhides=snooze\nhides=move\n' "$3" "$4" "$(field title "$made")" "$(field detail "$made")"
  openspot_kv data.words "$2"
  echo
}

# Adds the reminder or the event that the words make, and says so.
add() {
  added=$(openspot "$1" add "$2" </dev/null) || { printf '%s\n' "$added"; exit 1; }
  openspot notify "Added $(field title "$added")."
}

# Prints when the row of a reminder is due, its detail with no list.
due() { field detail "$1" | sed 's/ · [^·]*$//'; }

# Moves the reminder to the time of the words, and says when it is due.
move() {
  moved=$(openspot reminders move "$1" "$2" </dev/null) || { printf '%s\n' "$moved"; exit 1; }
  openspot notify "Moved $(field title "$moved") to $(due "$moved")."
}

# Prints the times of the page that moves the reminder, or the one time of the typed words, each with when the move
# makes it due. Words that name no time print nothing.
dates() {
  id=$1
  if [ -n "$2" ]; then set -- "$2" "$2"; else set -- 'In an hour' 'in an hour' 'This evening' evening Tomorrow tomorrow 'This weekend' weekend 'Next week' 'next week'; fi
  while [ $# -gt 1 ]; do
    if made=$(openspot reminders move "$id" --dry-run "$2" </dev/null 2>/dev/null); then
      printf 'item=to-%s\ntitle=%s\ndetail=%s\nicon=clock\nclose=false\n' "$(printf '%s' "$2" | tr ' ' -)" "$1" "$(due "$made")"
      openspot_kv data.words "$2"
      echo
    fi
    shift 2
  done
}

# Asks macOS for leave with a call outside a read. When the person said no, Openspot shows the link to the fix.
allow() {
  openspot "$@" </dev/null >/dev/null || exit 1
}

picked=$(value setting.calendars)
route=$(value openspot.route)

[ "$1" != openspot.setting.change ] || set -- "$(value openspot.name)"

case "$1" in
  show | openspot.sheet.text | openspot.calendar.change | openspot.reminders.change)
    case "$route" in move/*) dates "${route#move/}" "$(value openspot.value)"; exit 0 ;; esac
    clock
    events=$(events) || { printf '%s\n' "$events"; exit 1; }
    reminders=$(reminders) || { printf '%s\n' "$reminders"; exit 1; }
    day=$(day)
    card
    printf 'button=press\nparent=items\ntitle=Open\n\nbutton=join\nparent=items\ntitle=Join call\nshortcut=cmd+j\n\n'
    printf 'button=tick\nparent=items\ntitle=Mark as done\nshortcut=cmd+shift+c\nclose=false\n\nbutton=untick\nparent=items\ntitle=Mark as not done\nshortcut=cmd+shift+c\nclose=false\n\nbutton=snooze\nparent=items\ntitle=Snooze for an hour\nclose=false\n\nbutton=move\nparent=items\ntitle=Change date…\nclose=false\n\nbutton=calendars\nparent=items\ntitle=Choose calendars\nscope=spot\nclose=false\n\n'
    typed=$(value openspot.value)
    if [ -n "$typed" ]; then
      adding reminders "$typed" reminder 'Add reminder'
      adding calendar "$typed" event 'Add event'
    fi
    [ "$events" != status=unasked ] || printf 'item=allow-calendar\nparent=items\ntitle=Allow Calendar\ndetail=Show your events here\nicon=calendar\nhides=join\nhides=tick\nhides=snooze\nhides=move\n\n'
    [ "$reminders" != status=unasked ] || printf 'item=allow-reminders\nparent=items\ntitle=Allow Reminders\ndetail=Show and tick your reminders here\nicon=checklist\nhides=join\nhides=tick\nhides=snooze\nhides=move\n\n'
    rows "$typed" "$(value openspot.alt)"
    ;;
  press)
    case "$route" in move/*) move "${route#move/}" "$(value openspot.item.data.words)"; openspot route back </dev/null; exit 0 ;; esac
    picked=$(value openspot.item)
    case "$picked" in
      allow-calendar) allow calendar events ;;
      allow-reminders) allow reminders due ;;
      add-reminder | add-event)
        noun=reminders
        [ "$picked" = add-event ] && noun=calendar
        add "$noun" "$(value openspot.item.data.words)"
        ;;
      reminder:*) openspot reminders show "$picked" </dev/null ;;
      *) openspot calendar show "$picked" </dev/null ;;
    esac
    ;;
  search)
    query=$(value openspot.query)
    case " $query " in *[[:space:]]/remind[[:space:]]*) ;; *) exit 0 ;; esac
    words=$(printf '%s\n' "$query" | sed -E 's#(^|[[:space:]])/remind([[:space:]]|$)# #; s/[[:space:]]+/ /g; s/^ //; s/ $//')
    [ -n "$words" ] || exit 0
    made=$(openspot reminders add --dry-run "$words" </dev/null 2>/dev/null) || exit 0
    if [ "$made" = status=unasked ]; then
      printf 'item=allow-reminders\ntitle=Allow Reminders\ndetail=Add reminders from the search\nicon=checklist\n\n'
      exit 0
    fi
    printf 'item=add-reminder\ntitle=%s\ndetail=%s\nicon=plus.circle\n' "$(field title "$made")" "$(field detail "$made")"
    openspot_kv data.words "$words"
    echo
    ;;
  command)
    words=$(value openspot.text)
    [ -n "$words" ] || { echo 'Type what to remind you of before /remind, such as call mom tomorrow at 10.' >&2; exit 1; }
    add reminders "$words"
    ;;
  calendars)
    hidden=$(hidden_ids)
    picked=$(value input.calendars)
    [ -z "$picked" ] || toggle $picked
    calendars_form
    ;;
  snooze) move "$(value openspot.item)" 'in an hour' ;;
  move) openspot route push "move/$(value openspot.item)" --title "$(value openspot.item.data.title)" </dev/null ;;
  tick | untick)
    state=$(value openspot.item.data.done)
    to=true
    [ "$state" = true ] && to=false
    openspot reminders done "$(value openspot.item)" "$to" </dev/null
    ;;
  join | *join:*)
    link=$(value openspot.item.data.meeting)
    [ -n "$link" ] || [ "$1" = join ] || link=$(events | awk -v id="item=${1#*join:}" 'BEGIN { RS = ""; FS = "\n" } $1 == id { for (i = 2; i <= NF; i++) if ($i ~ /^meeting=/) print substr($i, 9) }')
    [ -n "$link" ] || { echo 'This event has no call link.' >&2; exit 1; }
    open "$link"
    ;;
  *)
    ticked=$(value openspot.value)
    case "$ticked" in
      true | false) openspot reminders done "reminder:$1" "$ticked" </dev/null ;;
    esac
    ;;
esac
