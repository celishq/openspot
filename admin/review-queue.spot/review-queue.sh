#!/bin/sh
export LC_ALL=en_US.UTF-8
. "$OPENSPOT_SH"

judged="$OPENSPOT_DATA/judged.jsonl"
proposed="$OPENSPOT_DATA/proposed.json"

# Makes a jq value safe for one line of a text block, and says how long ago a time in seconds since 1970 was.
defs='def esc: gsub("\\\\"; "\\\\") | gsub("\n"; "\\n");
def ago: (now - .) as $s | if $s < 3600 then "\(($s / 60) | floor) min ago" elif $s < 86400 then "\(($s / 3600) | floor) h ago" else "\(($s / 86400) | floor) d ago" end;'

# Notes a release that this spot approved or rejected, so its row keeps its place with a mark until the next open.
note() {
  jq -c --arg event "$1" --arg verdict "$2" '.[] | select(.event == $event) | . + {verdict: $verdict}' "$proposed" >> "$judged"
}

# Asks for the reason of this action, under this title, when the call gave none.
ask_reason() {
  [ -z "$(value reason)" ] || return 1
  printf 'form=%s\ntitle=%s\n\nfield=reason\ntitle=Reason\nplaceholder=Why, for the author\nrequired=true\n' "$1" "$2"
}

case "$1" in
  show | openspot.store.proposal)
    case "$(value openspot.event)" in
      openspot.panel.open | openspot.sheet.open) rm -f "$judged" ;;
    esac
    list=$(openspot store proposed --json) || exit 1
    [ -n "$list" ] || list='[]'
    listed=$(openspot store list --json 2> /dev/null) || listed=
    [ -n "$listed" ] || listed='[]'
    printf '%s' "$list" > "$proposed"
    count=$(printf '%s' "$list" | jq length)
    if [ "$count" -eq 0 ]; then said="Nothing waiting"; else said="$count waiting"; fi
    printf 'frame=\ndetail=%s\nclass=gap-inner\n\nnumber=count\nvalue=%s\ntitle=Waiting\nclass=menubar:flex\n\nbox=items\nrole=list\n\n' "$said" "$count"
    printf 'button=approve\nparent=items\ntitle=Approve\nshortcut=cmd+return\n\nbutton=reject\nparent=items\ntitle=Reject\nshortcut=cmd+backspace\n\nbutton=reveal\nparent=items\ntitle=Show in Finder\nshortcut=cmd+shift+r\n\n'
    printf 'button=remove\nparent=items\ntitle=Remove from Store\n\n'
    { printf '%s' "$list" | jq -c '.[]'; [ -f "$judged" ] && cat "$judged"; } | jq -s -r "$defs"'
      unique_by(.event) | sort_by(-.created) | .[]
      | "item=\(.event)\nparent=items\ntitle=\("\(.title) \(.version)" | esc)\ndetail=\("\(.created | ago) · \(.author) · \(if .tests then "Tests" else "No tests" end)" | esc)"
        + "\nicon=\({approved: "checkmark.circle", rejected: "xmark.circle"}[.verdict // ""] // "shippingbox")"
        + ({approved: "\ncolor=good", rejected: "\ncolor=bad"}[.verdict // ""] // "") + "\nhides=remove\n"'
    printf '%s' "$listed" | jq -r "$defs"'
      .[] | select(.store != null)
      | "item=\(.item)\nparent=items\ntitle=\(.title | esc)\ndetail=In the Store\nicon=bag\nhides=approve\nhides=reject\nhides=reveal\n"'
    ;;
  press)
    openspot store open "$(value openspot.item)" >/dev/null
    ;;
  approve)
    event=$(value openspot.item)
    openspot store approve "$event" >/dev/null || exit 1
    note "$event" approved
    ;;
  reject)
    ask_reason reject Reject && exit 0
    event=$(value openspot.item)
    openspot store reject "$event" "$(value reason)" >/dev/null || exit 1
    note "$event" rejected
    ;;
  remove)
    ask_reason remove "Remove from Store" && exit 0
    openspot store remove "$(value openspot.item)" "$(value reason)" > /dev/null || exit 1
    ;;
  reveal)
    open "$(openspot store open "$(value openspot.item)")"
    ;;
esac
