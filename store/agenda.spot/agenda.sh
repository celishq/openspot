#!/bin/sh
. "$OPENSPOT_SH"

# Prints the ids of the calendars and lists that Agenda hides: those of the calendars setting once the person picks, and
# until then each calendar the person unticked in Calendar, or with none, each subscribed calendar, such as one of
# holidays, each calendar of birthdays, and each the person can't change, such as a colleague's.
hidden_ids() {
  picked=$(value setting.calendars)
  if [ -n "$picked" ]; then printf '%s' "$picked"; return 0; fi
  openspot calendar calendars </dev/null | awk 'BEGIN { RS = ""; FS = "\n" }
    /\nhidden=true(\n|$)/ { unticked = unticked substr($1, 6) " " }
    /\ntype=(subscription|birthday|read-only)(\n|$)/ { typed = typed substr($1, 6) " " }
    END { printf "%s", (unticked != "" ? unticked : typed) }'
}

# Prints a --hide flag for each calendar and list that Agenda hides.
hides() { for id in $hidden; do printf -- '--hide %s ' "$id"; done; }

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

events() { openspot calendar events --days 3 $(hides) </dev/null; }
reminders() { openspot reminders due --days 3 $(hides) </dev/null; }

# Prints one key of the first block of the text.
field() { printf '%s\n' "$2" | sed -n "s/^$1=//p" | head -n 1; }

# Keeps today, the time of now and the two days after, so that the card and the list read the clock once.
clock() {
  set -- $(date '+%F %H:%M') $(date -v+1d +%F) $(date -v+2d '+%F %A')
  today=$1 now=$2 next1=$3 next2=$4 name2=$5
}

# Prints the card: the next event and its time in the menu bar, its time alone on the small card, and the list on each
# other card.
card() {
  { read -r value; read -r time; read -r title; read -r color; } <<NEXT
$(printf '%s\n' "$events" | awk -v today="$today" -v now="$now" -v next1="$next1" -v name2="$name2" -v unasked="$([ "$events" = status=unasked ] && echo 1)" '
  BEGIN { RS = ""; FS = "\n" }
  /^item=/ && !/\nallday=true/ {
    for (i = 2; i <= NF; i++) { cut = index($i, "="); key[substr($i, 1, cut - 1)] = substr($i, cut + 1) }
    found = 1
    exit
  }
  END {
    if (unasked) { print "Allow\nAllow\nShow your calendar here\n"; exit }
    if (!found) { print "Free\nFree\nNothing on today or tomorrow\n"; exit }
    time = substr(key["start"], 12, 5); day = substr(key["start"], 1, 10); title = key["title"]; value = time
    split(time, at, ":"); split(now, here, ":")
    left = at[1] * 60 + at[2] - here[1] * 60 - here[2] + (day == next1 ? 1440 : day > next1 ? 2880 : 0)
    if (key["value"] == "true") { value = "Now"; time = "Now" }
    else if (left < 60) value = "in " left " min"
    else if (day == next1) title = title " · tomorrow"
    else if (day > next1) title = title " · " name2
    printf "%s\n%s\n%s\n%s\n", value, time, title, key["color"]
  }')
NEXT
  printf 'frame=\nclass=gap-part\nrecents=false\nvalue=next\n\nitems=items\nclass=card:hidden\n\n'
  printf 'box=head\nclass=hidden bar:flex flex-row gap-part grow\n\n'
  printf 'number=next\nparent=head\nclass=grow\nvalue=%s\ntitle=%s\ncolor=%s\n\n' "$value" "$title" "$color"
  printf 'number=at\nclass=hidden small:flex grow\nvalue=%s\ntitle=%s\n\n' "$time" "$title"
  list
}

# Prints the list of the strip, wide, square and large cards: a row for each event and open reminder, today first and
# then the next days, each after a small head with its name. Each row holds a bar in the colour of its calendar or list,
# its title and its time. On the strip and large cards, which are four cells wide, a reminder has a tick in place of its
# bar, an event of a whole day says so, and an event whose call is on or starts within 10 minutes has a button that
# joins it. The strip and wide cards show the first 2 rows, and the
# square and large cards the first 6, a head included, so a size shows only whole rows.
list() {
  printf 'box=list\nclass=hidden strip:flex wide:flex square:flex large:flex gap-0.5 grow\n\n'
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
      if ($1 ~ /^item=event:/) {
        day = substr(key["start"], 1, 10)
        if (day < today) day = today
        ends = substr(key["end"], 1, 10) == day
        if (key["allday"] == "true") { order = day "T00:00:00"; when = "All day"; span = when }
        else if (key["value"] == "true") { order = key["start"]; when = "Now"; span = ends ? "until " hm(key["end"]) : when }
        else { order = key["start"]; when = hm(key["start"]); span = ends ? when "–" hm(key["end"]) : when }
        joins = key["meeting"] != "" && (key["value"] == "true" || key["start"] <= soon)
        printf "%s\t%s\te\t%s\t%s\t%s\t%s\t%s\t%s\n", day, order, substr($1, 6), title, key["color"], when, (joins ? substr($1, 6) : ""), span
      } else {
        if (key["done"] == "true") next
        day = substr(key["due"], 1, 10)
        if (day == "" || day < today) { day = today; order = today "T00:00:01" } else order = key["due"]
        when = key["allday"] == "true" || key["due"] == "" ? "" : hm(key["due"])
        if (key["tone"] == "bad") when = "Late"
        printf "%s\t%s\tr\t%s\t%s\t%s\t%s\t\t%s\n", day, order, substr($1, 15), title, key["color"], when, when
      }
    }' | sort | awk -v today="$today" -v at="${today}T$now" -v next1="$next1" -v next2="$next2" -v name2="$name2" \
      -v unasked="$([ "$events" = status=unasked ] && echo 1)" '
    BEGIN { FS = "\t"; slots = 6; label[next1] = "Tomorrow"; label[next2] = name2 }
    function sizes(row) { return row <= 2 ? "strip:flex wide:flex square:flex large:flex" : "square:flex large:flex" }
    function start(kind) {
      rows++
      printf "%s=row%d\nparent=list\nclass=hidden %s h-4 shrink-0", kind, rows, sizes(rows)
    }
    function now() {
      if (!marked && due && !active) {
        printf "box=now\nparent=list\nclass=hidden %s relative h-px shrink-0\n\n", sizes(rows + 1)
        printf "box=now-mark\nparent=now\nclass=absolute right-0 w-10 h-px flex-row items-center\n\n"
        printf "box=now-line\nparent=now-mark\nclass=grow h-px bg-bad\n\nbox=now-dot\nparent=now-mark\nclass=size-1.5 shrink-0 rounded-full bg-bad\n\n"
      }
      marked = 1
    }
    function line(words) { start("text"); printf " font-detail font-semibold text-secondary\ntitle=%s\n\n", words }
    rows >= slots { next }
    $1 != shown {
      if ($1 != today) {
        if (rows == 0) line(unasked ? "Allow Calendar to show your day" : "Nothing else today")
        if (rows + 2 > slots) { rows = slots; next }
        if (shown == today) now()
        line(label[$1])
      }
      shown = $1
    }
    {
      if ($1 == today && $7 != "Now" && $2 >= at) now()
      if ($1 == today) { due++; if ($7 == "Now") active = 1 }
      start("box")
      printf " flex-row items-center gap-1.5 strip:gap-2 large:gap-2\n\n"
      tint = $6 == "" ? "" : "color=" $6 "\n"
      if ($3 == "e") {
        printf "box=row%d-mark\nparent=row%d\nclass=w-1 strip:w-3 large:w-3 shrink-0 self-stretch items-center\n\n", rows, rows
        printf "box=row%d-bar\nparent=row%d-mark\nclass=w-1 grow rounded-full bg-current\n%s\n", rows, rows, tint
        printf "text=row%d-title\nparent=row%d\ntitle=%s\nclass=grow truncate\n\n", rows, rows, $5
      } else {
        printf "box=row%d-bar\nparent=row%d\nclass=w-1 shrink-0 self-stretch rounded-full bg-current strip:hidden large:hidden\n%s\n", rows, rows, tint
        printf "text=row%d-title\nparent=row%d\ntitle=%s\nclass=grow truncate strip:hidden large:hidden\n\n", rows, rows, $5
        printf "switch=%s\nparent=row%d\nclass=hidden strip:flex large:flex grow\ntype=tick\ntitle=%s\nvalue=false\n%s\n", $4, rows, $5, tint
      }
      look = $7 == "Now" ? "font-semibold bg-bad rounded-full px-1.5" : $7 == "Late" ? "text-bad" : "text-secondary"
      printf "text=row%d-time\nparent=row%d\ntitle=%s\nclass=shrink-0 font-detail tabular-nums %s%s\n\n", rows, rows, $7, look, ($7 == "All day" ? " hidden strip:flex large:flex" : $9 != $7 ? " strip:hidden large:hidden" : "")
      if ($9 != $7) printf "text=row%d-span\nparent=row%d\ntitle=%s\nclass=hidden strip:flex large:flex shrink-0 font-detail tabular-nums %s\n\n", rows, rows, $9, look
      if ($8 != "") printf "button=join:%s\nparent=row%d\nicon=video\ntitle=Join\nclass=hidden strip:flex large:flex shrink-0\n\n", $8, rows
    }
    END { if (rows == 0) line(unasked ? "Allow Calendar to show your day" : "Nothing on these days") }'
}

# Prints the items of the sheet: the events and the reminders by time, each with the actions that fit it, and a reminder
# with no date at the top of today. With texts,
# such as the typed text and each other form of it, it keeps the items whose title or detail holds any of them.
rows() {
  printf '%s\n\n%s\n' "$events" "$reminders" | TEXTS=$(printf '%s\n' "$@") awk -v today="$today" '
    BEGIN { RS = ""; FS = "\n"; count = split(tolower(ENVIRON["TEXTS"]), texts, "\n") }
    /^item=(event|reminder):/ {
      title = ""; detail = ""; meeting = 0; done = 0; at = today "T00:00:01"
      for (i = 1; i <= NF; i++) {
        if ($i ~ /^(start|due)=/) at = substr($i, index($i, "=") + 1, 19)
        if ($i ~ /^title=/) title = substr($i, 7)
        if ($i ~ /^detail=/) detail = substr($i, 8)
        if ($i ~ /^meeting=/) meeting = 1
        if ($i == "done=true") done = 1
      }
      shown = tolower(title " " detail)
      found = count == 0
      for (t = 1; t <= count; t++) if (texts[t] != "" && index(shown, texts[t])) found = 1
      if (!found) next
      row = $1 "\001parent=items"
      for (i = 2; i <= NF; i++) row = row "\001" $i
      if ($1 ~ /^item=reminder:/) row = row "\001hides=join\001" (done ? "hides=tick" : "hides=untick")
      else row = row "\001hides=tick\001hides=untick" (meeting ? "" : "\001hides=join")
      printf "%s\t%s\001\001\n", at, row
    }' | sort -s -t "$(printf '\t')" -k1,1 | cut -f2- | tr '\001' '\n'
}

# Prints an item that adds what the person typed, with what the words will make as its detail.
adding() {
  made=$(openspot "$1" add --dry-run "$2" </dev/null 2>/dev/null) || return 0
  [ "$made" != status=unasked ] || return 0
  printf 'item=add-%s\nparent=items\ntitle=%s\ndetail=%s · %s\nicon=plus.circle\nhides=join\nhides=tick\n' "$3" "$4" "$(field title "$made")" "$(field detail "$made")"
  openspot_kv words "$2"
  echo
}

# Adds the reminder or the event that the words make, and says so.
add() {
  added=$(openspot "$1" add "$2" </dev/null) || { printf '%s\n' "$added"; exit 1; }
  openspot toast "Added $(field title "$added")."
}

# Asks macOS for leave with a call outside a read. When the person said no, Openspot shows the link to the fix.
allow() {
  openspot "$@" </dev/null >/dev/null || exit 1
}

case "$1" in
  show | sheet.text | calendar.change | reminders.change)
    hidden=$(hidden_ids)
    clock
    events=$(events) || { printf '%s\n' "$events"; exit 1; }
    reminders=$(reminders) || { printf '%s\n' "$reminders"; exit 1; }
    card
    printf 'button=press\nparent=items\ntitle=Open\n\nbutton=join\nparent=items\ntitle=Join call\nshortcut=cmd+j\n\n'
    printf 'button=tick\nparent=items\ntitle=Mark as done\nshortcut=cmd+shift+c\nclose=false\n\nbutton=untick\nparent=items\ntitle=Mark as not done\nshortcut=cmd+shift+c\nclose=false\n\nbutton=calendars\nparent=items\ntitle=Choose calendars\nscope=spot\nclose=false\n\n'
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
        add "$noun" "$(value item.words)"
        ;;
      reminder:*) openspot reminders show "$picked" </dev/null ;;
      *) openspot calendar show "$picked" </dev/null ;;
    esac
    ;;
  search)
    words=$(value input.text | sed -E 's#(^|[[:space:]])/remind([[:space:]]|$)# #; s/[[:space:]]+/ /g; s/^ //; s/ $//')
    [ -n "$words" ] || exit 0
    made=$(openspot reminders add --dry-run "$words" </dev/null 2>/dev/null) || exit 0
    if [ "$made" = status=unasked ]; then
      printf 'item=allow-reminders\ntitle=Allow Reminders\ndetail=Add reminders from the search\nicon=checklist\n\n'
      exit 0
    fi
    printf 'item=add-reminder\ntitle=%s\ndetail=%s\nicon=plus.circle\n' "$(field title "$made")" "$(field detail "$made")"
    openspot_kv words "$words"
    echo
    ;;
  command)
    words=$(value input.text)
    [ -n "$words" ] || { echo 'Type what to remind you of before /remind, such as call mom tomorrow at 10.' >&2; exit 1; }
    add reminders "$words"
    ;;
  calendars)
    hidden=$(hidden_ids)
    picked=$(value input.calendars)
    [ -z "$picked" ] || toggle $picked
    calendars_form
    ;;
  tick | untick)
    state=$(value item.done)
    to=true
    [ "$state" = true ] && to=false
    openspot reminders done "$(value item)" "$to" </dev/null
    ;;
  join:*)
    hidden=$(hidden_ids)
    events=$(events) || exit 1
    link=$(printf '%s\n' "$events" | awk -v id="item=${1#join:}" 'BEGIN { RS = ""; FS = "\n" } $1 == id { for (i = 2; i <= NF; i++) if ($i ~ /^meeting=/) print substr($i, 9) }')
    [ -n "$link" ] || { echo 'This event has no call link.' >&2; exit 1; }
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
