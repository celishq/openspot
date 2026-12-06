#!/bin/sh

# One process answers every call. The call that turns Caffeinate on stays open while `caffeinate` runs, so Openspot
# keeps this process until it ends, and a quit of Openspot ends `caffeinate` too. With the lid on, a hold also runs
# `openspot power lid-closed`, which keeps the Mac awake with the lid closed for as long as it runs, and every end of
# the hold ends it.
held=
watcher=
until=0
picked=
lid=
display=
lidded=
holder=
fault=
named=
quiet_tty=
process_rows=

awake() {
  [ -n "$watcher" ] && kill -0 "$watcher" 2>/dev/null
}

# Tells whether the hold picked keeps the Mac awake while a process runs, which `picked` names as `pid.<id>`.
watching() {
  case $picked in pid.*) return 0 ;; *) return 1 ;; esac
}

# Tells whether this Mac has a lid, as macOS reports a clamshell state only for one that has. Read once, at the start.
has_lid() {
  [ -n "$lidded" ] || if ioreg -r -k AppleClamshellState -d 1 2>/dev/null | grep -q AppleClamshellState; then lidded=true; else lidded=false; fi
  [ "$lidded" = true ]
}

# Tells whether a hold keeps the Mac working with the lid closed, which only a Mac with a lid can. The setting is read
# from Openspot once, at its first use, which each call makes before it prints the sheet in a subshell, where a read
# would be lost.
lid_on() {
  has_lid || { lid=false; return 1; }
  [ -n "$lid" ] || lid=$(openspot setting get lid-closed </dev/null 2>/dev/null)
  [ "$lid" = true ] || lid=false
  [ "$lid" = true ]
}

# Keeps the lid-closed setting.
lid_keep() {
  lid=$1
  openspot setting set lid-closed "$1" </dev/null >/dev/null 2>&1
}

# Tells whether a hold keeps the display on, which it does unless the setting says false. Read once, as `lid_on` is.
display_on() {
  [ -n "$display" ] || display=$(openspot setting get display-on </dev/null 2>/dev/null)
  [ "$display" = false ] || display=true
  [ "$display" = true ]
}

# Keeps the display-on setting.
display_keep() {
  display=$1
  openspot setting set display-on "$1" </dev/null >/dev/null 2>&1
}

# Starts `openspot power lid-closed` and reads its first line, `on` or the line that says why it cannot hold. Sets
# `holder` to its process while it holds, or `fault` to that line.
lid_hold() {
  mkdir -p "$OPENSPOT_DATA"
  pipe=$OPENSPOT_DATA/lid.$$
  rm -f "$pipe"
  mkfifo "$pipe" || { fault="Openspot cannot start the lid-closed hold."; return 1; }
  openspot power lid-closed </dev/null >"$pipe" 2>&1 &
  holder=$!
  first=
  read -r first <"$pipe"
  rm -f "$pipe"
  [ "$first" = on ] && return 0
  holder=
  fault=$first
  return 1
}

# Ends the `caffeinate` of the id given once the terminal named stays quiet for 10 minutes, and leaves the file given
# to say so. Runs in the background, so that its names stay its own.
quiet_watch() {
  trap 'kill $nap 2>/dev/null; exit 0' TERM
  quiet_left=60
  while :; do
    sleep "$quiet_left" &
    nap=$!
    wait $nap
    quiet_left=$(( 600 - $(date +%s) + $(stat -f %m "/dev/$1" 2>/dev/null || date +%s) ))
    [ "$quiet_left" -le 0 ] || continue
    : >"$2"
    kill "$3"
    exit 0
  done
}

# Ends what a hold runs: `caffeinate`, and the lid hold when there is one.
let_go() {
  kill $(jobs -p) $holder 2>/dev/null
}

# Prints the seconds that a hold has left, or 0 when it runs until it is stopped.
remaining() {
  if [ "$until" = 0 ]; then
    echo 0
    return
  fi
  seconds=$(( until - $(date +%s) ))
  [ "$seconds" -gt 0 ] || seconds=1
  echo "$seconds"
}

# Prints how long the Mac stays awake, which the card shows while the call that turned it on runs.
left() {
  if watching; then
    echo "Until $named ends"
    return
  fi
  seconds=$(remaining)
  if [ "$seconds" = 0 ]; then
    echo "Until off"
    return
  fi
  minutes=$(( (seconds + 59) / 60 ))
  if [ "$minutes" -ge 60 ]; then
    echo "$(( minutes / 60 ))h $(( minutes % 60 ))m left"
  else
    echo "${minutes}m left"
  fi
}

# Prints what the card shows while a hold runs: the time left, and that the lid can close when it holds the lid.
card() {
  if [ -n "$holder" ]; then echo "$(left) · lid closed"; else left; fi
}

# Prints the item of one duration. The item of the duration that runs carries the id of its call, so that a pick of it
# is a new call that starts it again, and not a second press that would stop it, and shows the time it has left.
duration() {
  if awake && [ "$1" = "$picked" ]; then
    printf 'item=%s.%s\ntitle=%s\ndetail=%s\n' "$1" "$held" "$2" "$(left)"
  else
    printf 'item=%s\ntitle=%s\n' "$1" "$2"
  fi
}

# Prints the items of the sheet, with Turn off first while the Mac is kept awake.
sheet() {
  printf 'box=list\nrole=list\nrecents=false\n\n'
  printf 'field=search\nvariant=search\nplaceholder=Search or type minutes\n\n'
  printf 'button=press\ntitle=Select\n\n'
  printf 'button=start\ntitle=Keep awake for…\nscope=spot\nplaceholder=Minutes, such as 45\n\n'
  awake && printf 'item=off\ntitle=Turn off\n\n'
  duration 1800 '30 minutes'; echo
  duration 7200 '2 hours'; echo
  duration 0 'Until turned off'; echo
  printf 'item=process\ntitle=While a process runs…\naction=route push processes\n\n'
  printf 'item=display-row\ntitle=Keep the display on\ndetail=Off lets the screen lock\nicon=display\npin=bottom\nclose=false\n\nfield=display\nparent=display-row\ntype=bool\nvalue=%s\n' "${display:-true}"
  [ "$lidded" = true ] || return 0
  printf '\nitem=lid-row\ntitle=Work with the lid closed\ndetail=Can grow hot in a bag\nicon=laptopcomputer\npin=bottom\nclose=false\n\nfield=lid\nparent=lid-row\ntype=bool\nvalue=%s\n' "${lid:-false}"
}

# Prints the blocks on stdin, with only the rows whose title, detail or keywords hold the text given, in any case.
# With `times`, when no row holds it and it is a time, such as `45`, `2h`, `1h 30m` or `1:30`, up to a week, it adds a
# row that keeps the Mac awake for that time.
narrowed() {
  awk -v text="$1" -v times="${2:-}" 'BEGIN { RS = ""; ORS = "\n\n"; text = tolower(text) }
    /^field=[^\n]*\nparent=/ { split($0, line, "\n"); if (shown[substr(line[2], 8)]) print; next }
    !/^item=/ { print; next }
    {
      words = ""
      n = split($0, line, "\n")
      for (i = 1; i <= n; i++) if (line[i] ~ /^(title|detail|keywords)=/) words = words " " tolower(substr(line[i], index(line[i], "=") + 1))
      if (index(words, text)) { print; kept++; shown[substr(line[1], 6)] = 1 }
    }
    END {
      if (times == "" || kept) exit
      t = text
      gsub(/ /, "", t)
      if (t ~ /^[0-9]+(m|min|mins|minute|minutes)?$/) m = t + 0
      else if (t ~ /^[0-9]+(h|hr|hrs|hour|hours)$/) m = (t + 0) * 60
      else if (t ~ /^[0-9]+h[0-9]+(m|min)?$/) { split(t, part, "h"); m = part[1] * 60 + part[2] }
      else if (t ~ /^[0-9]+:[0-5][0-9]$/) { split(t, part, ":"); m = part[1] * 60 + part[2] }
      if (m < 1 || m > 10080) exit
      if (m < 60) said = m == 1 ? "1 minute" : m " minutes"
      else if (m % 60 == 0) said = m == 60 ? "1 hour" : m / 60 " hours"
      else said = int(m / 60) "h " m % 60 "m"
      printf "item=%d\ntitle=Keep awake for %s\n", m * 60, said
    }'
}

# Runs `caffeinate` for the duration picked, or for the seconds given after it, or until it is stopped, in a watcher
# that ends the call when it ends by itself. A hold on a process of a terminal also ends when that terminal stays
# quiet, and says so. With the display off, the display may sleep and the screen lock. Fails when
# the lid is on but the Mac refuses to hold it, which turns the lid off.
hold() {
  held=$1
  picked=$2
  seconds=${3:-$2}
  ! watching || seconds=0
  if [ "$seconds" = 0 ]; then until=0; else until=$(( $(date +%s) + seconds )); fi
  if display_on; then flags=-di; else flags=-i; fi
  closed=true
  holder=
  if lid_on && ! lid_hold; then
    closed=
    lid_keep false
  fi
  (
    trap 'let_go; exit 0' TERM
    if watching; then caffeinate $flags -w "${picked#pid.}" &
    elif [ "$seconds" = 0 ]; then caffeinate $flags &
    else caffeinate $flags -t "$seconds" &
    fi
    awake_id=$!
    mark=$OPENSPOT_DATA/quiet.$$
    rm -f "$mark"
    if watching && [ -n "$quiet_tty" ]; then
      mkdir -p "$OPENSPOT_DATA"
      quiet_watch "$quiet_tty" "$mark" "$awake_id" &
    fi
    wait $awake_id
    let_go
    if [ -f "$mark" ]; then
      rm -f "$mark"
      openspot notify "Caffeinate is off. $named wrote nothing for 10 minutes." </dev/null >/dev/null 2>&1
    fi
    watcher=
    printf 'end=%s\n---\n%s\n---\n' "$1" "$(sheet)"
  ) &
  watcher=$!
  [ -n "$closed" ]
}

# Starts a hold on a call, as `hold` takes it, and prints the head that keeps the call running. A new pick, with no
# seconds given, gets a toast, and so does a hold that lost the lid.
begin() {
  if ! hold "$@"; then
    openspot notify "$(toast "$2" lost)"
  elif [ $# -lt 3 ]; then
    openspot notify "$(toast "$2")"
  fi
  printf '%s%s\n---\ncall=%s\n---\nframe=\ndetail=%s\n---\n' "$ended" "$(sheet)" "$1" "$(card)"
}

# Stops `caffeinate`, and sets `ended` to the frame that ends the call that turned it on.
release() {
  ended=
  awake || { watcher=; held=; return 0; }
  kill "$watcher" 2>/dev/null
  wait "$watcher" 2>/dev/null
  watcher=
  ended="end=$held
---
"
  held=
}

# Reads the processes of the Mac, with lines `place<tab>id<tab>folder<tab>branch`, `quiet<tab>terminal<tab>time` and
# `app<tab>id<tab>name<tab>bundle` before them, and prints, as `mode` asks, a line of the ids of the rows and one of the
# person's terminals, each after a letter, or a section for each terminal app with a row for each program that one of
# its shells started, and a section of the apps in the Dock. A row shows its folder and its branch, or its command cut
# in the middle to keep its start and its end, over its program and how long it has run or been quiet. An app's row
# shows its icon and how long it has run.
process_awk='
function base(path) { sub(/ .*/, "", path); sub(/.*\//, "", path); sub(/^-/, "", path); return path }
function shell(name) { return name ~ /^(zsh|bash|sh|fish|dash|ksh|tcsh|login|tmux|screen)$/ }
function app(args) { return match(args, /\/[^\/]+\.app\//) ? substr(args, RSTART + 1, RLENGTH - 6) : "" }
function terminal(p,  steps, owner_app) {
  while ((p in command) && steps++ < 64) {
    if (tty[p] == "??") { owner_app = app(command[p]); return owner_app != "" ? owner_app : name[p] }
    p = parent[p]
  }
  return ""
}
function since(time,  days, parts, n, h, m, s) {
  days = 0
  if (index(time, "-")) { days = substr(time, 1, index(time, "-") - 1) + 0; time = substr(time, index(time, "-") + 1) }
  n = split(time, parts, ":")
  h = n == 3 ? parts[1] + 0 : 0; m = parts[n - 1] + 0; s = parts[n] + 0
  if (days) return days "d " h "h"
  if (h) return h "h " m "m"
  if (m) return m "m"
  return s "s"
}
function age(p,  quiet) {
  quiet = (tty[p] in written) ? now - written[tty[p]] : 0
  return quiet >= 60 ? "quiet " since(int(quiet / 86400) "-" int(quiet % 86400 / 3600) ":" int(quiet % 3600 / 60) ":00") : "running " since(elapsed[p])
}
function inside(text, at,  byte) { byte = substr(text, at, 1); return byte >= "\200" && byte < "\300" }
function middle(text,  head, tail) {
  if (length(text) <= width) return text
  head = int((width - 1) / 2)
  tail = length(text) - (width - 1 - head) + 1
  while (head > 0 && inside(text, head + 1)) head--
  while (tail <= length(text) && inside(text, tail)) tail++
  return substr(text, 1, head) "…" substr(text, tail)
}
function place(p,  where, flat) {
  where = folder[p] == ENVIRON["HOME"] ? "~" : folder[p]
  sub(/.*\//, "", where)
  flat = branch[p]
  gsub(/\//, "-", flat)
  return flat == "" || flat == where ? where : where " · " branch[p]
}
function words(text) {
  gsub(/[ \/,]+-*/, "\nkeywords=", text)
  sub(/^-*/, "", text)
  return text
}
function shown(p) {
  return owner[p] == me && tty[p] != "??" && !shell(name[p]) && shell(name[parent[p]])
}
/^place\t/ { split($0, field, "\t"); folder[field[2]] = field[3]; branch[field[2]] = field[4]; next }
/^app\t/ { split($0, field, "\t"); docked[++docks] = field[2]; label[field[2]] = field[3]; bundle[field[2]] = field[4]; next }
/^quiet\t/ { split($0, field, "\t"); sub(/^\/dev\//, "", field[2]); if (field[3] != "") written[field[2]] = field[3]; next }
{
  order[++count] = $1
  parent[$1] = $2; owner[$1] = $3; tty[$1] = $4; elapsed[$1] = $5
  args = $0
  sub(/^ *[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ +/, "", args)
  command[$1] = args
  name[$1] = base(args)
}
END {
  for (i = 1; i <= count; i++) {
    p = order[i]
    if (!shown(p)) continue
    if (mode == "ids") { ids = ids (ids == "" ? "" : ",") p; continue }
    group = terminal(parent[p])
    if (group == "") group = tty[p]
    if (!(group in section)) { section[group] = ++groups; title[groups] = group }
    line = command[p]
    sub(/^[^ ]*\//, "", line)
    rows[section[group]] = rows[section[group]] sprintf("item=pid.%s\nparent=terminal-%d\ntitle=%s\ndetail=%s · %s\nkeywords=%s\n\n", p, section[group], middle(p in folder ? place(p) : line), name[p], age(p), words(line))
  }
  if (mode == "ids") {
    for (i = 1; i <= count; i++) if (owner[order[i]] == me && tty[order[i]] != "??" && !seen[tty[order[i]]]++) terminals = terminals " /dev/" tty[order[i]]
    print "i" ids
    print "t" terminals
    exit
  }
  for (i = 1; i <= docks; i++) {
    p = docked[i]
    if (p in elapsed) apps = apps sprintf("item=pid.%s\nparent=apps\ntitle=%s\ndetail=running %s\nicon=%s\nkeywords=%s\n\n", p, label[p], since(elapsed[p]), bundle[p], words(label[p] " " bundle[p]))
  }
  printf "field=search\nvariant=search\nplaceholder=Search processes\n\nbox=list\nrole=list\n\n"
  for (g = 1; g <= groups; g++) printf "text=terminal-%d-head\nparent=list\nclass=font-section\nvalue=%s\n\nbox=terminal-%d\nparent=list\n\n%s", g, title[g], g, rows[g]
  if (apps != "") printf "text=apps-head\nparent=list\nclass=font-section\nvalue=Apps\n\nbox=apps\nparent=list\n\n%s", apps
}'

# Prints the branch of the git repository that holds the folder given, read from its HEAD file with no process, or
# nothing when no repository holds it or its HEAD names no branch.
branch_of() {
  up=$1
  repository=
  while [ -n "$up" ]; do
    if [ -d "$up/.git" ]; then
      repository=$up/.git
    elif [ -f "$up/.git" ]; then
      read -r repository <"$up/.git"
      repository=${repository#gitdir: }
      case $repository in /*) ;; *) repository=$up/$repository ;; esac
    fi
    [ -z "$repository" ] || break
    up=${up%/*}
  done
  [ -n "$repository" ] && [ -f "$repository/HEAD" ] || return 0
  read -r head_line <"$repository/HEAD"
  case $head_line in 'ref: refs/heads/'*) echo "${head_line#ref: refs/heads/}" ;; esac
}

# Prints a line `place<tab>id<tab>folder<tab>branch` for each process of the ids given, joined by commas.
places() {
  [ -n "$1" ] || return 0
  lsof -a -d cwd -p "$1" -Fpn 2>/dev/null | awk '/^p/ { id = substr($0, 2) } /^n/ { print id "\t" substr($0, 2) }' |
    while IFS='	' read -r id dir; do
      printf 'place\t%s\t%s\t%s\n' "$id" "$dir" "$(branch_of "$dir")"
    done
}

# Prints a line `app<tab>id<tab>name<tab>bundle` for each app that runs with a place in the Dock, other than Openspot.
docked() {
  lsappinfo list 2>/dev/null | awk '
    /^ *[0-9]+\) "/ { name = $0; sub(/^ *[0-9]+\) "/, "", name); sub(/" ASN.*/, "", name); id = ""; path = "" }
    /^ *bundleID="/ { id = $0; sub(/^ *bundleID="/, "", id); sub(/".*/, "", id) }
    /^ *bundle path="/ { path = $0; sub(/^ *bundle path="/, "", path); sub(/".*/, "", path) }
    /^ *pid = / && /type="Foreground"/ && id !~ /^openspot[.]celis[.]ai/ { printf "app\t%s\t%s\t%s\n", $3, name, path }'
}

# Prints a line `quiet<tab>terminal<tab>time` with the time of the last write to each terminal given.
writes() {
  [ -z "$1" ] || stat -f 'quiet%t%N%t%m' $1 2>/dev/null
}

# Prints the search field, the sections of the terminal apps and the rows of their programs, oldest first, and then
# a section of the apps that run. A row whose terminal has written nothing for a minute says how long it is quiet.
processes() {
  mkdir -p "$OPENSPOT_DATA"
  listing=$OPENSPOT_DATA/apps.$$
  docked >"$listing" &
  lister=$!
  table=$(ps -A -o pid=,ppid=,uid=,tty=,etime=,args= 2>/dev/null | sort -k4,4 -k1,1n)
  me=$(id -u)
  found=$(printf '%s\n' "$table" | awk -v mode=ids -v me="$me" "$process_awk")
  ids=${found%%
*}
  terminals=${found#*
}
  wait $lister
  { places "${ids#i}"; writes "${terminals#t}"; cat "$listing"; printf '%s\n' "$table"; } | awk -v mode=rows -v me="$me" -v now="$(date +%s)" -v width=30 "$process_awk"
  rm -f "$listing"
}

# Prints a value of the stdin of the call, whose lines follow its arguments in the block of the call.
given() {
  given_rest=$input
  while [ -n "$given_rest" ]; do
    given_line=${given_rest%%
*}
    given_rest=${given_rest#*
}
    case $given_line in "$1="*) printf '%s' "${given_line#"$1"=}"; return 0 ;; esac
  done
}

# Prints the toast of a hold of that many seconds, which says, after `lost`, that it could not work with the lid closed,
# and why.
toast() {
  if watching; then
    on="Caffeinate is on until $named ends"
  else
    minutes=$(( $1 / 60 ))
    if [ "$1" = 0 ]; then on="Caffeinate is on until you turn it off"
    elif [ "$minutes" -ge 120 ]; then on="Caffeinate is on for $(( minutes / 60 )) hours"
    elif [ "$minutes" -eq 60 ]; then on="Caffeinate is on for 1 hour"
    elif [ "$minutes" -eq 1 ]; then on="Caffeinate is on for 1 minute"
    else on="Caffeinate is on for $minutes minutes"
    fi
  fi
  if [ "$2" = lost ]; then
    echo "$on, but not with the lid closed. $fault"
  else
    echo "$on"
  fi
}

# Answers one call. Each answer is one write, so that it never mixes with the frame of a watcher that ends. The call
# that turns Caffeinate on prints the items before it starts, and then only a head with the time left, which the card
# shows while that call runs: a call that prints items is not shown as running.
serve() {
  lid_on
  display_on
  item=$(given input.openspot.item)
  page=$(given input.openspot.route)
  case "$1 ${item:-$page}" in
    'press off')
      release
      openspot notify 'Caffeinate is off'
      printf '%scall=%s\n---\nend=%s\n---\n%s\n---\n' "$ended" "$call" "$call" "$(sheet)"
      ;;
    'openspot.sheet.text '*)
      text=$(given input.openspot.value)
      if [ "$page" = processes ]; then
        [ -n "$process_rows" ] || process_rows=$(processes)
        printf 'call=%s\n---\n%s\n---\nend=%s\n---\n' "$call" "$(printf '%s\n' "$process_rows" | narrowed "$text")" "$call"
      else
        printf 'call=%s\n---\n%s\n---\nend=%s\n---\n' "$call" "$(sheet | narrowed "$text" times)" "$call"
      fi
      ;;
    start*)
      minutes=$(given input.minutes)
      case $minutes in
        '')
          printf 'call=%s\n---\nform=start\ntitle=Keep your Mac awake\n\nfield=minutes\ntitle=Minutes\nplaceholder=45\n---\nend=%s\n---\n' "$call" "$call"
          ;;
        *[!0-9]* | 0*)
          openspot notify 'Caffeinate takes minutes as a number, such as 45.'
          printf 'call=%s\n---\n%s\n---\nend=%s\n---\n' "$call" "$(sheet)" "$call"
          ;;
        *)
          release
          begin "$call" $(( minutes * 60 ))
          ;;
      esac
      ;;
    'lid '* | 'display '*)
      if awake; then
        seconds=$(remaining)
        release
        "$1"_keep "$(given input.openspot.value)"
        begin "$call" "$picked" "$seconds"
      else
        "$1"_keep "$(given input.openspot.value)"
        printf 'call=%s\n---\n%s\n---\nend=%s\n---\n' "$call" "$(sheet)" "$call"
      fi
      ;;
    press\ [0-9]*)
      release
      begin "$call" "${item%%.*}"
      ;;
    press\ pid.*)
      if program=$(ps -o comm= -p "${item#pid.}" 2>/dev/null) && [ -n "$program" ]; then
        release
        named=${program##*/}
        quiet_tty=$(ps -o tty= -p "${item#pid.}" 2>/dev/null | tr -d ' ')
        [ "$quiet_tty" != '??' ] || quiet_tty=
        begin "$call" "$item"
      else
        openspot notify 'That process has ended. Pick one that still runs.'
        process_rows=$(processes)
        printf 'call=%s\n---\n%s\n---\nend=%s\n---\n' "$call" "$process_rows" "$call"
      fi
      ;;
    'show processes')
      process_rows=$(processes)
      printf 'call=%s\n---\n%s\n---\nend=%s\n---\n' "$call" "$process_rows" "$call"
      ;;
    *)
      process_rows=
      now=
      awake && now="call=$held
---
frame=
detail=$(card)
---
"
      printf 'call=%s\n---\n%s\n---\nend=%s\n---\n%s' "$call" "$(sheet)" "$call" "$now"
      ;;
  esac
}

call=
input=
while IFS= read -r line; do
  case $line in
    call=*) call=${line#call=}; input=; set -- ;;
    arg=*) set -- "$@" "${line#arg=}" ;;
    stop=*)
      if [ "${line#stop=}" = "$held" ]; then
        release
        printf '%s%s\n---\n' "$ended" "$(sheet)"
      fi
      ;;
    '')
      [ -z "$call" ] || serve "$@"
      call=
      ;;
    *) [ -z "$call" ] || input="$input$line
" ;;
  esac
done
release
