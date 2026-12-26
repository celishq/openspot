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
def filled: map(select(. != ""))[0] // "";
def named($url; $site): ($url | brand) as $label
  | (if ($site | length) > 0 and ($site | length) <= 30 then $site else $label end) as $service
  | [$service, $label, ($url | host) | plain | select(. != "")] as $names
  | (gsub("\\s+"; " ") | gsub("^ | $"; "") | without($names)) as $page
  | if ($page | says_nothing) or ($page | plain | IN($names[])) then $service
    elif $page | plain | startswith($service | plain) then $page
    else "\($service): \($page)" end;
def described($first; $tab; $page):
  ([$tab.title, $page.title] | (map(select(says_nothing | not)) + .) | filled) as $title
  | ([$tab.site, $page.site] | filled) as $site
  | (if $first != "" and .title == $first and (.url | is_web) then .url as $url | .title = ($title | named($url; $site)) else . end)
  | (if (.description // "") == "" then .description = ([$tab.description, $page.description] | filled) else . end)
  | (if $title != "" then .original = $title else . end);
def in_folders: (reduce (.[] | .folder // "" | select(. != "")) as $name ([]; if index([$name]) then . else . + [$name] end)) as $names
  | [.[] | select((.folder // "") == "")], ($names[] as $name | [.[] | select(.folder == $name)]);
def in_order($order):
  if $order == "Recently added" then [sort_by(-(.added // 0))]
  elif $order == "Recently used" then [sort_by(-(.used // 0))]
  else [in_folders] end | .[];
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
  jq -nc --arg title "$(value input.title)" --arg url "$(value input.url)" --arg description "$(value input.description)" --arg folder "$(value input.folder)" '{$title, $url, $description, $folder}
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
  change --arg id "$1" --arg first "$2" --argjson tab "$3" --argjson page "$4" "$words"'map(if .id == $id then described($first; $tab; $page) else . end)'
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
placeholder=From the page

field=folder
title=Folder
value=\($v.folder // "" | esc)
placeholder=None"'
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
          | (if $v.folder != "" then .folder = $v.folder else . end)
        else . end)
      else . + [{id: $id, title: $title, url: $v.url, description: $v.description, folder: $v.folder, added: (now | floor)}] end' || exit 1
  keep_id=$(load | jq -r --argjson v "$keep_values" "$words"'($v.url | key) as $key | first(.[] | select(.url | key == $key)) | .id')
  keep_page=$(read_link "$keep_values" </dev/null)
  describe "$keep_id" "$keep_first" "$1" "$keep_page" || exit 1
  [ -z "$route" ] || openspot route back
  openspot select "$keep_id"
}

# Prints the web links of an exported bookmarks file as a JSON list, each with its title and the path of its folder, and
# leaves out the reading list, which is a queue and not a place to come back to.
bookmarks() {
  case "$1" in
    *.[zZ][iI][pP]) unzip -p "$1" '*ookmarks*.html' 2>/dev/null ;;
    *) cat "$1" ;;
  esac | jq -Rsc "$words"'
    def text: gsub("<[^>]*>"; "") | gsub("&lt;"; "<") | gsub("&gt;"; ">") | gsub("&quot;"; "\"") | gsub("&#0*39;|&apos;"; "\u0027") | gsub("&nbsp;"; " ") | gsub("&amp;"; "&") | gsub("^\\s+|\\s+$"; "");
    reduce splits("\r?\n") as $line ({path: [], next: null, found: []};
      if $line | test("<h3"; "i") then .next = ($line | {name: (capture("<h3[^>]*>(?<name>.*?)</h3>"; "i").name // "" | text), bar: test("PERSONAL_TOOLBAR_FOLDER|>Favorites<"; "i"), queue: test("com[.]apple[.]ReadingList"; "i")})
      elif $line | test("<dl"; "i") then .path += [.next] | .next = null
      elif $line | test("</dl"; "i") then .path |= .[:-1]
      else ($line | capture("<a\\s[^>]*?href=\"(?<url>[^\"]*)\"(?:[^>]*?add_date=\"(?<added>[0-9]{1,10})\")?[^>]*>(?<title>.*?)</a>"; "i") // null) as $link
        | (.path | map(select(. != null))) as $path
        | if $link == null or ($link.url | is_web | not) or any($path[]; .queue) then .
          else .found += [{url: ($link.url | text), title: ($link.title | text), added: ($link.added | if . then tonumber else null end), folder: ($path | if length > 1 and .[0].bar then .[1:] else . end | map(.name) | join(" › "))}] end
      end) | .found'
}

# Adds each bookmark whose page has no link yet, then reads the pages in the background, eight at a time, so that a long
# list shows at once.
import_bookmarks() {
  import_found=$(value input.files | while IFS= read -r file || [ -n "$file" ]; do bookmarks "$file"; done | jq -sc 'add // []')
  if [ "$import_found" = '[]' ]; then
    echo "Openspot found no bookmarks in this file. Export them from your browser again." >&2
    exit 1
  fi
  import_before=$(load | jq length)
  import_batch=$(uuidgen)
  printf '%s' "$import_found" | change --arg batch "$import_batch" --slurpfile found /dev/stdin "$words"'(now | floor) as $now
    | reduce ($found[0] | to_entries[]) as {key: $n, value: $new} ({list: ., keys: (map({key: (.url | key), value: true}) | from_entries)};
      ($new.url | key) as $key
      | if .keys[$key] then . else .keys[$key] = true
          | .list += [$new + {id: "\($batch)-\($n)", title: ($new.title | . as $title | $new.url as $url | $title | named($url; "")), original: $new.title, description: "", added: ($new.added // $now)}] end) | .list' || exit 1
  import_added=$(($(load | jq length) - import_before))
  case $import_added in
    0) openspot notify "Links already has all of these bookmarks." ; return ;;
    1) openspot notify "Added 1 link to Links." ;;
    *) openspot notify "Added $import_added links to Links." ;;
  esac
  read_pages "$import_batch" </dev/null >/dev/null 2>&1 &
}

# Reads the page of each link of an import, and fills in what each batch of pages says with one change.
read_pages() {
  pages=$(mktemp -d) || exit 1
  load | jq -c --arg batch "$1" '.[] | select(.id | startswith($batch)) | {id, title, original, url}' | {
    count=0
    while IFS= read -r link; do
      { printf '%s' "$link" | jq -c --argjson page "$(read_link "$link")" '. + {page: $page}' > "$pages/$count.json"; } &
      count=$((count + 1))
      [ $((count % 8)) -ne 0 ] || { wait; keep_pages; }
    done
    wait
    keep_pages
  }
  rm -rf "$pages"
}

# Fills in what the pages of one batch say, and clears them.
keep_pages() {
  set -- "$pages"/*.json
  [ -e "$1" ] || return 0
  jq -c . "$@" | change --slurpfile pages /dev/stdin "$words"'($pages | map({key: .id, value: .}) | from_entries) as $said
    | map($said[.id] as $new | if $new then described($new.title; {title: $new.original, site: "", description: ""}; $new.page) else . end)'
  rm -f "$@"
}

none='{"title":"","site":"","description":""}'

prepare

item=$(value openspot.item)
route=$(value openspot.route)

case "$1" in
  show)
    case "$route" in
      import)
        printf 'frame=\n\nbox=guide\nrole=guide\ntitle=Bring your bookmarks to Links\n'
        openspot_item export 'Export them from your browser' 'In Safari, choose File › Export Browsing Data to File' square.and.arrow.up parent=guide
        openspot_item drop 'Drop the file on the Links card' 'Or press Tab in the panel, and pick Import Bookmarks' square.and.arrow.down parent=guide
        openspot_item keep 'Your folders and their order stay' 'Each page is read once, for its name and description' folder parent=guide
        exit 0
        ;;
      new:*)
        form new "New link" "${route#new:}"
        exit 0
        ;;
      edit:*)
        form edit "Edit link" "$(load | jq -c --arg id "${route#edit:}" '.[] | select(.id == $id)')"
        exit 0
        ;;
    esac
    printf 'box=list\nrole=list\nhotkeys=true\nnew=new\n'
    case $(value setting.order) in '' | 'Your order') printf 'reorder=move\n' ;; esac
    printf '\n'
    printf 'button=copy\ntitle=Copy\nshortcut=cmd+return\nscope=item\n\n'
    printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+r\nscope=item\n\n'
    printf 'button=edit\ntitle=Edit\nshortcut=cmd+e\nscope=item\nclose=false\n\n'
    printf 'button=delete\ntitle=Delete\nshortcut=cmd+backspace\nscope=item\nconfirm=Deleting the link.\nclose=false\n\n'
    printf 'button=new\ntitle=New link\nshortcut=cmd+n\nscope=spot\nclose=false\nplaceholder=Link to add\n\n'
    printf 'button=how-to-import\ntitle=Import Bookmarks…\nscope=spot\nclose=false\n\n'
    [ -s "$data" ] || exit 0
    set --
    kept=$(kept_icons)
    for icon in "$icons"/*.png; do [ -e "$icon" ] && set -- "$@" "${icon##*/}"; done
    jq -r --arg icons "$icons" --arg home "$HOME" --argjson kept "$kept" --arg order "$(value setting.order)" "$esc$words"'$ARGS.positional as $found | [in_order($order)] | to_entries[] | .key as $n | .value | (if $order == "" or $order == "Your order" then .[0].folder // "" else "" end) as $folder
      | (if $folder != "" then "text=folder-\($n)-head\nparent=list\nclass=font-section\nvalue=\($folder | esc)\n\nbox=folder-\($n)\nparent=list\n" else empty end),
        (.[] | (if $folder != "" then "parent=folder-\($n)\n" else "parent=list\n" end) as $parent
      | if (.url | test("^[/~]")) then
          "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\(.url | esc)\nicon=\(.url | if startswith("~") then $home + .[1:] else . end | esc)\n\($parent)"
        else
          (.url | sub("^[a-zA-Z][a-zA-Z0-9+.-]*:(//)?"; "") | sub("[/?#].*$"; "")) as $host | (.url | place) as $place
          | (if (.description // "") != "" then .description else $place end) as $detail
          | "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\($detail | esc)\nhides=reveal\n\($parent)"
          + ([$place, (.url | brand), .original // "", $folder | select(. != "" and . != $detail) | "keywords=\(esc)\n"] | add // "")
          + (if $kept[.url] then "icon=\($kept[.url] | esc)\n" elif ($found | index($host + ".png")) then "icon=\("\($icons)/\($host).png" | esc)\n" else "icon=link\n" end)
        end)' "$data" --args "$@"
    ;;
  add)
    tab=$(jq -nc --arg title "$(value openspot.title)" --arg site "$(value openspot.site)" --arg description "$(value openspot.description)" \
      '{$title, $site, $description}')
    keep_link "$tab"
    ;;
  how-to-import)
    openspot route push import --title "Import Bookmarks"
    ;;
  import)
    import_bookmarks
    ;;
  new)
    # Asks on a page of its own, filled with what the call gave, until its form sends a link.
    if ! openspot_has title || [ -z "$(value input.url)" ]; then
      openspot route push "new:$(jq -nc --arg title "$(value input.title)" --arg url "$(value input.url)" --arg description "$(value input.description)" --arg folder "$(value input.folder)" '{$title, $url, $description, $folder}')" --title "New link"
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
    change --arg id "$item" --arg title "$title" --argjson v "$values" 'map(if .id == $id then .title = $title | .url = $v.url | .description = $v.description | .folder = $v.folder else . end)' || exit 1
    page=$(read_link "$values" </dev/null)
    describe "$item" "$first" "$none" "$page" || exit 1
    [ -z "$route" ] || openspot route back
    openspot select "$item"
    ;;
  move)
    change --arg id "$item" --arg before "$(value openspot.before)" --arg after "$(value openspot.after)" "$words"'([in_folders] | add // []) as $all
      | ($all[] | select(.id == $id)) as $moved
      | [$all[] | select(.id != $id)
        | if .id == $before then ($moved + {folder: (.folder // "")}), . elif .id == $after then ., ($moved + {folder: (.folder // "")}) else . end]
      | if length == ($all | length) then . else $all end'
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
    change --arg id "$item" 'map(if .id == $id then .used = (now | floor) else . end)' 2>/dev/null || :
    ;;
esac
