#!/bin/sh

# A delete waits for the delete before it, so two quick deletes never write over each other. A save keeps no lock, since
# a stop of its icon fetch must reach this process.
[ "$1" != delete ] || [ -n "${LINKS_LOCKED-}" ] || LINKS_LOCKED=1 exec lockf -k "$OPENSPOT_DATA/links.lock" "$0" "$@"

data="$OPENSPOT_DATA/links.json"
icons="$OPENSPOT_DATA/icons"
. "$OPENSPOT_SH"

# Makes a jq value safe for one line of a text block.
esc='def esc: gsub("\\\\"; "\\\\") | gsub("\n"; "\\n");'

# Makes the list once, with the folder shortcuts.
prepare() {
  [ -e "$data" ] && return
  jq -nc '[
    {id: "downloads", title: "Downloads", url: "~/Downloads"},
    {id: "documents", title: "Documents", url: "~/Documents"}
  ]' | store
}

load() {
  if [ -s "$data" ]; then cat "$data"; else echo '[]'; fi
}

store() {
  cat > "$data.$$" && mv "$data.$$" "$data"
}

# Prints where a link goes, with the home folder written out.
link() {
  load | jq -e -j --arg id "$1" --arg home "$HOME" '.[] | select(.id == $id) | .url
    | if startswith("~") then $home + .[1:] else . end' || {
    echo "This link is gone." >&2
    exit 1
  }
}

# Stops with a message when a path no longer leads anywhere.
check_path() {
  case "$1" in
    /*)
      if [ ! -e "$1" ]; then
        echo "Openspot cannot find $1." >&2
        exit 1
      fi
      ;;
  esac
}

# Prints the form values as one JSON object, with a full link, named by the link when it has no name. A path stays as
# it is.
checked() {
  jq -nc --arg title "$(value input.title)" --arg url "$(value input.url)" '{$title, $url} | .url |= (gsub("^\\s+|\\s+$"; "") | if test("^[/~]") or test("^[a-zA-Z][a-zA-Z0-9+.-]*:") then . else "https://" + . end)
    | if (.url | test("^[/~]") | not) and (.url | test("\\s")) then error("bad") else . end
    | if .title == "" then .title = .url else . end' 2>/dev/null || {
    echo "Enter a link with no spaces, or a path." >&2
    exit 1
  }
}

# A stop of the call that fetches ends this process: the half-copied icon goes with it.
trap 'rm -f "$icons"/.*."$$"; exit 143' TERM INT

# Copies the icon that openspot link read finds for a site to the host's icon file, or marks a site that has none. A
# site that can't be reached is tried again at the next save.
fetch_icon() {
  answer=$(openspot link read "$1/" 2>/dev/null) || return 0
  mkdir -p "$icons"
  found=$(printf '%s\n' "$answer" | sed -n 's/^icon=//p')
  if [ -n "$found" ] && cp "$found" "$icons/.$2.$$" && mv "$icons/.$2.$$" "$icons/$2.png"; then
    return 0
  fi
  rm -f "$icons/.$2.$$"
  touch "$icons/$2.none"
}

# Looks for the icon of the saved link's site when it has none, inside the call that saved the link, so that Openspot
# ends the fetch with the call. A site with no icon is tried again at a save of a link to it a week or more after the
# last try.
fetch_missing() {
  printf '%s' "$1" | jq -r '.url | capture("^(?<origin>https?://(?<host>[^/?#]+))") | "\(.origin) \(.host)"' |
    while read -r origin host; do
      [ -d "$icons" ] && find "$icons" -name "$host.none" -mtime +7 -delete
      if [ ! -e "$icons/$host.png" ] && [ ! -e "$icons/$host.none" ]; then
        fetch_icon "$origin" "$host"
      fi
    done
}

# Prints the form of this action, with this title and these values.
form() {
  jq -nr --arg action "$1" --arg title "$2" --argjson v "$3" "$esc"'"form=\($action)\ntitle=\($title)

field=url
title=Link
value=\($v.url | esc)
required=true
placeholder=example.com or ~/Downloads

field=title
title=Name
value=\($v.title | esc)"'
}

# Keeps the link of the call as a new one, and selects it.
keep_link() {
  keep_values=$(checked) || exit 1
  keep_id=$(uuidgen)
  load | jq -c --arg id "$keep_id" --argjson v "$keep_values" '. + [{id: $id, title: $v.title, url: $v.url}]' | store
  fetch_missing "$keep_values" >/dev/null 2>&1 </dev/null
  openspot select "$keep_id"
}

prepare

item=$(value openspot.item)

case "$1" in
  show)
    printf 'box=list\nrole=list\nhotkeys=true\n\n'
    printf 'button=copy\ntitle=Copy\nshortcut=cmd+return\n\n'
    printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+r\n\n'
    printf 'button=edit\ntitle=Edit\nshortcut=cmd+e\nclose=false\n\n'
    printf 'button=delete\ntitle=Delete\nshortcut=cmd+backspace\nconfirm=Deleting the link.\nclose=false\n\n'
    printf 'button=new\ntitle=New link\nshortcut=cmd+n\nscope=spot\nclose=false\nplaceholder=Link to add\n\n'
    [ -s "$data" ] || exit 0
    set --
    for icon in "$icons"/*.png; do [ -e "$icon" ] && set -- "$@" "${icon##*/}"; done
    jq -r --arg icons "$icons" --arg home "$HOME" "$esc"'$ARGS.positional as $found | .[]
      | if (.url | test("^[/~]")) then
          "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\(.url | esc)\nicon=\(.url | if startswith("~") then $home + .[1:] else . end | esc)\n"
        else
          (.url | sub("^[a-zA-Z][a-zA-Z0-9+.-]*:(//)?"; "") | sub("[/?#].*$"; "")) as $host
          | "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\($host | esc)\nhides=reveal\n"
          + (if ($found | index($host + ".png")) then "icon=\("\($icons)/\($host).png" | esc)\n" else "icon=link\n" end)
        end' "$data" --args "$@"
    ;;
  add)
    keep_link
    ;;
  new)
    # Asks with its own form, filled with what the call gave, until the form sends a link.
    if ! openspot_has title || [ -z "$(value input.url)" ]; then
      form new "New link" "$(jq -nc --arg title "$(value input.title)" --arg url "$(value input.url)" '{$title, $url}')"
      exit 0
    fi
    keep_link
    ;;
  edit)
    if [ -z "$(value input.title)$(value input.url)" ]; then
      form edit "Edit link" "$(load | jq -c --arg id "$item" '.[] | select(.id == $id)')"
      exit 0
    fi
    values=$(checked) || exit 1
    load | jq -c --arg id "$item" --argjson v "$values" 'map(if .id == $id then .title = $v.title | .url = $v.url else . end)' | store
    fetch_missing "$values" >/dev/null 2>&1 </dev/null
    openspot select "$item"
    ;;
  delete)
    load | jq -c --arg id "$item" 'map(select(.id != $id))' | store
    ;;
  copy)
    url=$(link "$item") || exit 1
    printf '%s' "$url" | openspot clipboard copy
    openspot notify Copied
    ;;
  reveal)
    url=$(link "$item") || exit 1
    check_path "$url"
    open -R "$url"
    ;;
  press)
    url=$(link "$item") || exit 1
    check_path "$url"
    open "$url"
    ;;
esac
