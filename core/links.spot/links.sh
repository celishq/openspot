#!/bin/sh
data="$OPENSPOT_DATA/links.json"
icons="$OPENSPOT_DATA/icons"
lock="$OPENSPOT_DATA/links.lock"
. "$OPENSPOT_SH"

# Makes a jq value safe for one line of a text block.
esc='def esc: gsub("\\\\"; "\\\\") | gsub("\n"; "\\n");'

# Names a link by its service and page, and says which link two addresses share.
words='
def plain: ascii_downcase | gsub("[^[:alnum:]]"; "");
def is_web: test("^https?://"; "i");
def bare: sub("^[a-zA-Z][a-zA-Z0-9+.-]*:(//)?"; "") | sub("^www[.]"; ""; "i");
def host: bare | sub("[/?#].*$"; "");
def place: bare | sub("[?#].*$"; "") | sub("/+$"; "");
def key: if is_web then (host | ascii_downcase) + (bare | sub("^[^/?#]*"; "") | sub("^/+(?<rest>[?#].*)?$"; "\(.rest // "")") | sub("/+$"; "")) else . end;
def brand: (host | sub(":[0-9]+$"; "")) as $host | ($host | split(".")) as $parts | ($parts | length) as $count
  | if $count < 2 or ($host | test("^[0-9.]+$")) then $host
    else (if $count > 2 and ($parts[-1] | length) == 2 and ($parts[-2] | length) <= 3 then $parts[-3] else $parts[-2] end)
      | (.[:1] | ascii_upcase) + .[1:] end;
def says_sign_in: test("^(sign|log)[ -]?in\\b|\\b(sign|log)[ -]?in$"; "i");
def says_nothing: says_sign_in or test("^(home ?page|home|index|main page|start|untitled|welcome)?$"; "i");
def without($names):
  (capture("^(?<page>.*\\S)\\s+[|·•–—:-]\\s+(?<name>[^|·•–—]+)$") // {page: ., name: ""}) as $end
  | (if $end.name | plain | IN($names[]) then $end.page else . end)
  | (capture("^(?<name>[^|·•–—:]+?)(\\s+[|·•–—-]|:)\\s+(?<page>.+)$") // {page: ., name: ""}) as $start
  | if $start.name | plain | IN($names[]) then $start.page else . end;
def named($url; $site): ($url | brand) as $label
  | (if ($site | length) > 0 and ($site | length) <= 30 then $site else $label end) as $service
  | [$service, $label, ($url | host) | plain | select(. != "")] as $names
  | (gsub("\\s+"; " ") | gsub("^ | $"; "") | without($names)) as $page
  | if ($page | says_nothing) or ($page | plain | IN($names[])) then $service
    elif $page | plain | startswith($service | plain) then $page
    else "\($service): \($page)" end;
'

# Makes the list once, with the folder shortcuts.
prepare() {
  [ -e "$data" ] || first_list
}

first_list() (
  lockf 9
  [ -e "$data" ] && exit
  printf '%s\n' '[{"id":"downloads","title":"Downloads","url":"~/Downloads"},{"id":"documents","title":"Documents","url":"~/Documents"}]' > "$data.$$" && mv "$data.$$" "$data"
) 9> "$lock"

load() {
  if [ -s "$data" ]; then cat "$data"; else echo '[]'; fi
}

# Changes the list with a jq filter and its options, and keeps the list as it was when jq fails. Each change waits for the
# one before it, so two quick changes never write over each other.
change() (
  lockf 9
  [ -s "$data" ] || echo '[]' > "$data"
  if jq -c "$@" "$data" > "$data.$$"; then
    mv "$data.$$" "$data"
  else
    rm -f "$data.$$"
    echo "Openspot couldn't change your links, so the list is as it was." >&2
    exit 1
  fi
) 9> "$lock"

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

# Prints the form values as one JSON object, with a full link. A path stays as it is.
checked() {
  jq -nc --arg title "$(value input.title)" --arg url "$(value input.url)" --arg description "$(value input.description)" '{$title, $url, $description}
    | map_values(gsub("^\\s+|\\s+$"; "")) | .url |= if test("^[/~]") or test("^[a-zA-Z][a-zA-Z0-9+.-]*:") then . else "https://" + . end
    | if (.url | test("^[/~]") | not) and (.url | test("\\s")) then error("bad") else . end' 2>/dev/null || {
    echo "Enter a link with no spaces, or a path." >&2
    exit 1
  }
}

# Reads the saved link once, inside the call that saved it, so that Openspot keeps the icon of its site and ends the
# read with the call. Prints what its page says as one JSON object, with nothing from a page that only asks to sign in.
read_link() {
  printf '%s' "$1" | jq -r '.url | select(test("^https?://"))' | while read -r url; do
    openspot link read "$url" 2>/dev/null
  done | jq -Rsc "$words"'[split("\n")[] | select(contains("=")) | {key: .[:index("=")], value: .[index("=") + 1:]}] | from_entries
    | {title: (.title // ""), site: (.site // ""), description: (.description // "")}
    | if .title | says_sign_in then .title = "" | .description = "" else . end'
}

# Fills in the name and the description that the person left out, first from what the tab said and then from the page. A
# name that changed since the save stays.
describe() {
  change --arg id "$1" --arg first "$2" --argjson tab "$3" --argjson page "$4" "$words"'map(if .id == $id then
      ([$tab.title, $page.title] | map(select(. != "")) | (map(select(says_nothing | not)) + .)[0] // "") as $title
      | ([$tab.site, $page.site] | map(select(. != ""))[0] // "") as $site
      | (if $first != "" and .title == $first and (.url | is_web) then .url as $url | .title = ($title | named($url; $site)) else . end)
      | (if (.description // "") == "" then .description = ([$tab.description, $page.description] | map(select(. != ""))[0] // "") else . end)
      | (if $title != "" then .original = $title else . end)
    else . end)'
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
value=\($v.title | esc)
placeholder=From the page

field=description
title=Description
value=\($v.description // "" | esc)
placeholder=From the page"'
}

# Prints the name a link shows until its page is read.
first_name() {
  printf '%s' "$1" | jq -r --argjson tab "$2" "$words"'if .title != "" then .title elif .url | is_web then .url as $url | $tab.title | named($url; $tab.site) else .url end'
}

# Keeps the link of the call, or fills in the one that already leads to its page, leaves the page of its form, and
# selects it. What the browser's tab said comes as one JSON object.
keep_link() {
  keep_values=$(checked) || exit 1
  keep_title=$(first_name "$keep_values" "$1")
  keep_first=
  [ -n "$(printf '%s' "$keep_values" | jq -r .title)" ] || keep_first=$keep_title
  change --arg id "$(uuidgen)" --arg title "$keep_title" --argjson v "$keep_values" "$words"'($v.url | key) as $key
    | if any(.[]; .url | key == $key) then map(if .url | key == $key then
          (if $v.title != "" then .title = $v.title else . end) | (if $v.description != "" then .description = $v.description else . end)
        else . end)
      else . + [{id: $id, title: $title, url: $v.url, description: $v.description}] end' || exit 1
  keep_id=$(load | jq -r --argjson v "$keep_values" "$words"'($v.url | key) as $key | first(.[] | select(.url | key == $key)) | .id')
  keep_page=$(read_link "$keep_values" </dev/null)
  describe "$keep_id" "$keep_first" "$1" "$keep_page" || exit 1
  [ -z "$route" ] || openspot route back
  openspot select "$keep_id"
}

none='{"title":"","site":"","description":""}'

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
    jq -r --arg icons "$icons" --arg home "$HOME" --argjson kept "$kept" "$esc$words"'$ARGS.positional as $found | .[]
      | if (.url | test("^[/~]")) then
          "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\(.url | esc)\nicon=\(.url | if startswith("~") then $home + .[1:] else . end | esc)\n"
        else
          (.url | sub("^[a-zA-Z][a-zA-Z0-9+.-]*:(//)?"; "") | sub("[/?#].*$"; "")) as $host | (.url | place) as $place
          | (if (.description // "") != "" then .description else $place end) as $detail
          | "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\($detail | esc)\nhides=reveal\n"
          + ([$place, (.url | brand), .original // "" | select(. != "" and . != $detail) | "keywords=\(esc)\n"] | add // "")
          + (if $kept[.url] then "icon=\($kept[.url] | esc)\n" elif ($found | index($host + ".png")) then "icon=\("\($icons)/\($host).png" | esc)\n" else "icon=link\n" end)
        end' "$data" --args "$@"
    ;;
  add)
    tab=$(jq -nc --arg title "$(value openspot.title)" --arg site "$(value openspot.site)" --arg description "$(value openspot.description)" \
      '{$title, $site, $description}')
    keep_link "$tab"
    ;;
  new)
    # Asks on a page of its own, filled with what the call gave, until its form sends a link.
    if ! openspot_has title || [ -z "$(value input.url)" ]; then
      openspot route push "new:$(jq -nc --arg title "$(value input.title)" --arg url "$(value input.url)" --arg description "$(value input.description)" '{$title, $url, $description}')" --title "New link"
      exit 0
    fi
    keep_link "$none"
    ;;
  edit)
    if [ -z "$(value input.title)$(value input.url)" ]; then
      openspot route push "edit:$item" --title "Edit link"
      exit 0
    fi
    [ -z "$route" ] || item=${route#edit:}
    values=$(checked) || exit 1
    title=$(first_name "$values" "$none")
    first=
    [ -n "$(printf '%s' "$values" | jq -r .title)" ] || first=$title
    change --arg id "$item" --arg title "$title" --argjson v "$values" 'map(if .id == $id then .title = $title | .url = $v.url | .description = $v.description else . end)' || exit 1
    page=$(read_link "$values" </dev/null)
    describe "$item" "$first" "$none" "$page" || exit 1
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
