#!/bin/sh
. "$OPENSPOT_SH"
folder="${OPENSPOT_SPOTS:-$OPENSPOT_CONFIG/spots}"
runs="$OPENSPOT_DATA/runs"

# The spot whose Edit sheet this is, or nothing for New spot.
spot=${OPENSPOT_EDIT-}
if [ -n "$spot" ]; then
  placeholder="Describe a change to $spot"
else
  placeholder='Describe what you want to build'
fi

. "${0%/*}/agents.sh"
. "${0%/*}/agent-run.sh"
. "${0%/*}/agent-handoff.sh"

# Prints the id of the button that starts the next run: a new one for each run, so that runs go on side by side.
next_key() {
  count=$(cat "$OPENSPOT_DATA/count" 2>/dev/null || echo 0)
  printf 'build-%s' "$count"
}

# Prints the name of the logo of the agent $1, or fails when the app has none.
logo_of() {
  case $1 in
    agy) echo antigravity ;;
    copilot) echo github-copilot ;;
    amp | claude | codex | cursor | droid | gemini | goose | kimi | opencode | pi | qwen) echo "$1" ;;
    *) return 1 ;;
  esac
}

# Prints an option of the agent choice for each agent on this Mac, with its logo, or else the logo of the agent it runs as.
agent_options() {
  ways_here | awk -F '|' '!seen[$1]++ { print $1 "|" $2 }' | while IFS='|' read -r key name; do
    printf '\noption=%s\nparent=agent\n' "$key"
    openspot_kv title "$name"
    logo=$(logo_of "$key" || logo_of "$(way_of "$key" '' kind)") && openspot_kv icon "logo:$logo"
  done
}

# Prints an option of the place choice for each place of the agent $1, with the icon of the app it opens.
place_options() {
  ways_here | awk -F '|' -v a="$1" '$1 == a { print $3 "|" $4 "|" $5 }' | while IFS='|' read -r id name opens; do
    printf '\noption=%s\nparent=place\n' "$id"
    openspot_kv title "$name"
    case $id in
      openspot) icon=$(command -v openspot) && icon=${icon%%.app/*}.app ;;
      term-*) icon=$(app_path "$opens") ;;
      *) icon=$opens ;;
    esac
    [ ! -d "$icon" ] || openspot_kv icon "$icon"
  done
}

# Prints what is wrong with the spot of an Edit sheet, then the field with the words $1, then the agent and where it works, then Copy prompt with the words $2 and the
# button that sends. While it looks for the agents, the choices hold no option, so they spin, and the buttons are dimmed.
form() {
  me=$(chosen_agent)
  at=$(chosen_place "$me")
  printf '\nbox=form\nclass=flex-col gap-4\n'
  if [ -n "${OPENSPOT_EDIT_FAILURE-}" ]; then
    printf '\ntext=failure\nparent=form\nclass=font-detail text-bad line-clamp-4 shrink-0\n'
    openspot_kv value "$OPENSPOT_EDIT_FAILURE"
  fi
  printf '\nbox=top\nparent=form\nclass=flex-col gap-1\n'
  printf '\nfield=describe\nparent=top\nvariant=multiline\nclass=h-32\n'
  openspot_kv placeholder "$placeholder"
  openspot_kv value "$1"
  if [ -n "$looking" ] || [ -n "$at" ]; then
    dim=
    [ -z "$looking" ] || dim=' opacity-40'
    printf '\nbox=with\nparent=top\nclass=flex-col gap-0\n'
    printf '\nfield=agent\ntype=choice\nparent=with\nclass=h-8\ntitle=Agent\nvalue=%s\n' "$me"
    [ -n "$looking" ] || agent_options
    printf '\nfield=place\ntype=choice\nparent=with\nclass=h-8\ntitle=Runs in\nvalue=%s\n' "$at"
    [ -n "$looking" ] || place_options "$me"
    [ -z "$looking" ] || printf '\ntext=looking\nparent=with\nclass=font-detail text-secondary pt-1\nvalue=Finding the agents on this Mac…\n'
    [ -z "$live" ] || runs_section
    printf '\nbox=go\nparent=form\nclass=flex-col gap-2 shrink-0\n'
    # A build in Openspot keeps the panel, which shows its progress. One in an app or a terminal hides it, since the work
    # goes on there.
    printf '\nbutton=%s\nparent=go\naction=build\ntitle=Build\nclass=bg-accent%s\nshortcut=cmd+return\n' "$(next_key)" "$dim"
    [ "$at" != openspot ] && [ -z "$looking" ] || printf 'close=false\n'
    printf '\nbutton=copy\nparent=go\ntitle=%s\nshortcut=cmd+shift+return\nclose=false\n' "${2:-Copy prompt}"
    [ -z "$dim" ] || printf 'class=%s\n' "${dim# }"
  else
    printf '\nbox=go\nparent=form\nclass=flex-row gap-2\n'
    printf '\nbutton=copy\nparent=go\ntitle=%s\nclass=grow bg-accent\nshortcut=cmd+return\nclose=false\n' "${2:-Copy prompt}"
  fi
  printf '\nbutton=clear\ntitle=Clear\nscope=spot\nclose=false\n'
  [ -z "${OPENSPOT_EDIT_FILE-}" ] || printf '\nbutton=editor\ntitle=Open in editor\nscope=spot\n'
  printf '\nbutton=guide\ntitle=Read the guide\nscope=spot\n'
}

# Says whether a run was asked with the words of the field, which are then done.
is_asked() {
  asked=$(trimmed | tr '\n' ' ')
  [ -n "$asked" ] || return 1
  for live_id in $live; do
    [ "$(cat "$runs/$live_id/asked" 2>/dev/null)" = "$asked" ] && return 0
  done
  return 1
}

# Prints the sheet: the form with the words $1, and Copy prompt with the words $2.
sheet() {
  printf 'frame=\nclass=gap-section animate-layout\n'
  live=$(live_runs)
  if is_asked; then form '' "$2"; else form "$1" "$2"; fi
  [ -n "$spot" ] || printf '\nbutton=folder\ntitle=Open spots folder\nscope=spot\n\nbutton=skill\ntitle=Use Openspot from your agents\nscope=spot\n'
}

# Prints the prompt for the agent: to change the spot of this sheet, or to build a new one, as the words say.
prompt() {
  if [ -n "$spot" ]; then
    set -- "$spot" ${OPENSPOT_EDIT_FAILURE:+--failure "$OPENSPOT_EDIT_FAILURE"} ${1:+"$1"}
    openspot prompt change "$@"
  else
    openspot prompt new "$1"
  fi
}

# The words of the field: the ones that an open of the sheet brings, or else those in the form.
event=$(value openspot.event)
typed=
[ "$event" != openspot.sheet.open ] || typed=$(value openspot.query; printf x)
typed=${typed%x}
[ -n "$typed" ] || { typed=$(value input.describe; printf x) && typed=${typed%x}; }

# Prints the words of the field with no blank lines around them.
trimmed() {
  printf '%s' "$typed" | awk '{ lines[NR] = $0 } END { s = ""; for (i = 1; i <= NR; i++) s = s (i > 1 ? "\n" : "") lines[i]; sub(/^[ \t\n]+/, "", s); sub(/[ \t\n]+$/, "", s); printf "%s", s }'
}

# Keeps the words $1 in the timeline, tagged with the spot they change.
keep_prompt() {
  [ -n "$1" ] || return 0
  openspot timeline add text="$1" ${spot:+"tag=$spot"} > /dev/null
}

# Hands the words to the chosen agent where it works, and is done with them.
send() {
  text=$(trimmed)
  if [ -z "$text" ]; then
    openspot notify 'Describe it first.'
    sheet "$typed"
    return
  fi
  words=$(prompt "$text") || exit 1
  me=$(chosen_agent)
  at=$(chosen_place "$me")
  [ -n "$at" ] || { echo 'This Mac has no agent that New spot knows.' >&2; exit 1; }
  count=$(cat "$OPENSPOT_DATA/count" 2>/dev/null || echo 0)
  openspot_keep "$OPENSPOT_DATA/count" "$((count + 1))"
  keep_prompt "$text"
  mkdir -p "$folder"
  case $at in
    openspot) run "$me" "$words" ;;
    term-*) terminal "$me" "$(way_of "$me" "$at" opens)" "$words" ;;
    app-*) in_app "$at" "$(way_of "$me" "$at" opens)" "$words" ;;
  esac
  # Each sheet that lists a run draws itself again at the event that ends it, with the words typed since.
  [ "$at" = openspot ] || sheet ''
}

[ "$1" != build ] || [ -n "$all_ways" ] || look

case "$1" in
  show)
    sheet "$typed"
    case $event in '' | openspot.sheet.open) ;; *) exit 0 ;; esac
    printf -- '---\n'
    shown="$looking$all_ways"
    look
    [ "$all_ways" = "$shown" ] || sheet "$typed"
    ;;
  describe | new.run) sheet "$typed" ;;
  agent | place)
    chose=$(value openspot.value)
    [ -n "$chose" ] || exit 0
    openspot setting set "$1" "$chose" > /dev/null || exit 1
    if [ "$1" = agent ]; then agent=$chose; else place=$chose; fi
    sheet "$typed"
    ;;
  copy)
    text=$(trimmed)
    words=$(prompt "$text") || exit 1
    printf '%s' "$words" | openspot clipboard copy || exit 1
    keep_prompt "$text"
    openspot notify 'Prompt copied. Paste it into your agent.'
    sheet "$typed" '✓ Copied'
    printf -- '---\n'
    sleep 1.5
    sheet "$typed"
    ;;
  build) send ;;
  stop-*)
    # The row goes at once, and the run stops after the sheet shows without it, so that Stop never waits.
    id=${1#stop-}
    case $id in '' | *[!0-9]*) exit 1 ;; esac
    [ -d "$runs/$id" ] || exit 0
    rm -rf "${runs:?}/$id"
    sheet "$typed"
    printf -- '---\n'
    stop_run "$id"
    ;;
  clear)
    typed=
    sheet ""
    ;;
  editor)
    open -t "$OPENSPOT_EDIT_FILE"
    ;;
  guide)
    openspot guide --all > "$OPENSPOT_DATA/DOCS.md" && open "$OPENSPOT_DATA/DOCS.md"
    ;;
  folder)
    mkdir -p "$folder" && open "$folder"
    ;;
  skill)
    openspot app settings --at row/openspot/agent-skill
    ;;
  *)
    echo 'New spot cannot do that.' >&2
    exit 1
    ;;
esac
