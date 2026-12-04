#!/bin/sh

# Prints the value of a key in the first block of the grant.
field() {
  printf '%s\n' "$grant" | awk -v key="$1=" 'NF == 0 { exit } index($0, key) == 1 { print substr($0, length(key) + 1); exit }'
}

# Prints a line `access|title|state|restart|icon|color|how|why` for each step of the grant.
steps() {
  printf '%s\n' "$grant" | awk '
    function out() { if (item != "" && item != "grant") print item "|" f["title"] "|" f["state"] "|" f["restart"] "|" f["icon"] "|" f["color"] "|" f["how"] "|" f["why"] }
    NF == 0 { out(); item = ""; split("", f); next }
    { i = index($0, "="); k = substr($0, 1, i - 1); v = substr($0, i + 1) }
    k == "item" { item = v; next } { f[k] = v }
    END { out() }'
}

# Prints the tile of an access, its Settings icon on its Settings colour. Takes the step, its box, its icon and colour.
tile() {
  printf '\nbox=%s-tile\nparent=%s\nclass=size-7 shrink-0 rounded-inner bg-current items-center justify-center\ncolor=%s\n' "$1" "$2" "$4"
  printf '\nicon=%s-icon\nparent=%s-tile\nclass=size-4\nvalue=%s\n' "$1" "$1" "$3"
}

# Prints one step. A step done or still to come is one quiet line; the step the walk waits on is a tile with why it is
# needed and, for a switch in System Settings, where it is. Takes the access, its title, its state, its icon, its
# colour, the line of its switch and why.
step() {
  if [ "$3" != now ]; then
    printf '\nbox=%s\nparent=steps\nclass=flex-row items-center gap-3 px-3.5\n' "$1"
    tile "$1" "$1" "$4" "$5"
    printf '\ntext=%s-words\nparent=%s\nclass=grow text-secondary\ntitle=%s\n' "$1" "$1" "$2"
    [ "$3" = done ] && printf '\ntext=%s-state\nparent=%s\nclass=font-detail text-good\ntitle=Allowed\n' "$1" "$1"
    return 0
  fi
  printf '\nbox=%s\nparent=steps\nclass=gap-3 bg-tile rounded-inner p-3.5\n' "$1"
  printf '\nbox=%s-head\nparent=%s\nclass=flex-row items-start gap-3\n' "$1" "$1"
  tile "$1" "$1-head" "$4" "$5"
  printf '\nbox=%s-text\nparent=%s-head\nclass=grow gap-0.5\n' "$1" "$1"
  printf '\ntext=%s-words\nparent=%s-text\ntitle=%s\n' "$1" "$1" "$2"
  printf '\ntext=%s-why\nparent=%s-text\nclass=font-detail text-secondary\ntitle=%s\n' "$1" "$1" "$7"
  [ -n "$6" ] || return 0
  printf '\nbox=%s-place\nparent=%s\nclass=flex-row items-start gap-3\n' "$1" "$1"
  printf '\nbox=%s-gear-room\nparent=%s-place\nclass=w-7 shrink-0 items-center\n' "$1" "$1"
  printf '\nicon=%s-gear\nparent=%s-gear-room\nclass=size-4 text-secondary\nvalue=gearshape\n' "$1" "$1"
  printf '\ntext=%s-switch\nparent=%s-place\nclass=grow font-detail\ntitle=%s\n' "$1" "$1" "$6"
}

# Prints the ask in the words of macOS's own question: what the spot would like to do, its steps, then Allow, or
# Quit & Reopen for a step that needs Openspot to start again, and Not Now.
page() {
  grant=$(openspot access grant) || exit 1
  printf 'frame=\nclass=gap-4\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  if [ -z "$grant" ]; then
    printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=You’re all set\n'
    return
  fi
  printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=%s\n' "$(field ask)"
  printf '\nbox=steps\nclass=gap-3\n'
  steps | while IFS='|' read -r id title state restart icon color how why; do
    step "$id" "$title" "$state" "$icon" "$color" "$how" "$why"
  done
  printf '\nbox=end\nclass=gap-part pt-1\n'
  if steps | grep -q '^[^|]*|[^|]*|now|true|'; then
    printf '\nbutton=restart\nparent=end\ntitle=Quit & Reopen\nclass=bg-accent\nclose=false\n'
  else
    printf '\nbutton=open\nparent=end\ntitle=Allow\nclass=bg-accent\nclose=false\n'
  fi
  printf '\nbutton=later\nparent=end\ntitle=Not Now\nshortcut=escape\nclose=false\n'
}

case "$1" in
  show) page ;;
  open) exec openspot access grant --next ;;
  restart) exec openspot app restart ;;
  later) exec openspot route close ;;
  *)
    echo 'Allow cannot do that.' >&2
    exit 1
    ;;
esac
