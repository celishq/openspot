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
  printf '%s\n' '[{"id":"downloads","title":"Downloads","url":"~/Downloads"},{"id":"documents","title":"Documents","url":"~/Documents"}]' > "$data.$$" && mv "$data.$$" "$data"
}

load() {
  if [ -s "$data" ]; then cat "$data"; else echo '[]'; fi
}

# Changes the list with a jq filter and its options, and keeps the list as it was when jq fails.
change() {
  [ -s "$data" ] || echo '[]' > "$data"
  if jq -c "$@" "$data" > "$data.$$"; then
    mv "$data.$$" "$data"
  else
    rm -f "$data.$$"
    echo "Openspot couldn't change your links, so the list is as it was." >&2
    return 1
  fi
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

# Reads the saved link once, inside the call that saved it, so that Openspot keeps the icon of its site and ends the
# read with the call.
read_link() {
  printf '%s' "$1" | jq -r '.url | select(test("^https?://"))' | while read -r url; do
    openspot link read "$url" >/dev/null 2>&1
  done
}

# Prints the icon that Openspot kept for each saved web link, as one JSON object by link, from one read that asks the
# network nothing.
kept_icons() {
  urls=$(jq -r '.[].url | select(test("^https?://"))' "$data")
  set --
  while IFS= read -r url; do [ -n "$url" ] && set -- "$@" "$url"; done <<EOF
$urls
EOF
  [ $# -gt 0 ] || { echo '{}'; return; }
  openspot link read --cached "$@" 2>/dev/null | jq -Rs '[split("\n\n")[] | [split("\n")[] | select(contains("="))
    | {key: .[:index("=")], value: .[index("=") + 1:]}] | from_entries | select(.icon) | {(.url): .icon}] | add // {}'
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

# Keeps the link of the call as a new one, leaves the page of its form, and selects it.
keep_link() {
  keep_values=$(checked) || exit 1
  keep_id=$(uuidgen)
  change --arg id "$keep_id" --argjson v "$keep_values" '. + [{id: $id, title: $v.title, url: $v.url}]' || exit 1
  read_link "$keep_values" </dev/null
  [ -z "$route" ] || openspot route back
  openspot select "$keep_id"
}

prepare

item=$(value openspot.item)
route=$(value openspot.route)

case "$1" in
  show)
    case "$route" in
      new:*)
        form new "New link" "${route#new:}"
        exit 0
        ;;
      edit:*)
        form edit "Edit link" "$(load | jq -c --arg id "${route#edit:}" '.[] | select(.id == $id)')"
        exit 0
        ;;
    esac
    printf 'box=list\nrole=list\nhotkeys=true\nnew=new\n\n'
    printf 'button=copy\ntitle=Copy\nshortcut=cmd+return\n\n'
    printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+r\n\n'
    printf 'button=edit\ntitle=Edit\nshortcut=cmd+e\nclose=false\n\n'
    printf 'button=delete\ntitle=Delete\nshortcut=cmd+backspace\nconfirm=Deleting the link.\nclose=false\n\n'
    printf 'button=new\ntitle=New link\nshortcut=cmd+n\nscope=spot\nclose=false\nplaceholder=Link to add\n\n'
    [ -s "$data" ] || exit 0
    set --
    kept=$(kept_icons)
    for icon in "$icons"/*.png; do [ -e "$icon" ] && set -- "$@" "${icon##*/}"; done
    jq -r --arg icons "$icons" --arg home "$HOME" --argjson kept "$kept" "$esc"'$ARGS.positional as $found | .[]
      | if (.url | test("^[/~]")) then
          "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\(.url | esc)\nicon=\(.url | if startswith("~") then $home + .[1:] else . end | esc)\n"
        else
          (.url | sub("^[a-zA-Z][a-zA-Z0-9+.-]*:(//)?"; "") | sub("[/?#].*$"; "")) as $host
          | "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\($host | esc)\nhides=reveal\n"
          + (if $kept[.url] then "icon=\($kept[.url] | esc)\n" elif ($found | index($host + ".png")) then "icon=\("\($icons)/\($host).png" | esc)\n" else "icon=link\n" end)
        end' "$data" --args "$@"
    ;;
  add)
    keep_link
    ;;
  new)
    # Asks on a page of its own, filled with what the call gave, until its form sends a link.
    if ! openspot_has title || [ -z "$(value input.url)" ]; then
      openspot route push "new:$(jq -nc --arg title "$(value input.title)" --arg url "$(value input.url)" '{$title, $url}')" --title "New link"
      exit 0
    fi
    keep_link
    ;;
  edit)
    if [ -z "$(value input.title)$(value input.url)" ]; then
      openspot route push "edit:$item" --title "Edit link"
      exit 0
    fi
    [ -z "$route" ] || item=${route#edit:}
    values=$(checked) || exit 1
    change --arg id "$item" --argjson v "$values" 'map(if .id == $id then .title = $v.title | .url = $v.url else . end)' || exit 1
    read_link "$values" </dev/null
    [ -z "$route" ] || openspot route back
    openspot select "$item"
    ;;
  delete)
    change --arg id "$item" 'map(select(.id != $id))'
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
