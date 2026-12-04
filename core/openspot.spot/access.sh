#!/bin/sh

# Prints the value of a key in the first block of the grant.
field() {
  printf '%s\n' "$grant" | awk -v key="$1=" 'NF == 0 { exit } index($0, key) == 1 { print substr($0, length(key) + 1); exit }'
}

# Prints a line `access|title|state|restart|settings|place|why` for each step of the grant.
steps() {
  printf '%s\n' "$grant" | awk '
    function out() { if (item != "" && item != "grant") print item "|" f["title"] "|" f["state"] "|" f["restart"] "|" f["settings"] "|" f["place"] "|" f["why"] }
    NF == 0 { out(); item = ""; split("", f); next }
    { i = index($0, "="); k = substr($0, 1, i - 1); v = substr($0, i + 1) }
    k == "item" { item = v; next } { f[k] = v }
    END { out() }'
}

# Prints a callout with a gear that says where the switch of a step is, for a step whose access turns on only in
# System Settings. Takes the box it goes in, the access, whether it opens System Settings, its place and its classes.
place() {
  [ "$3" = true ] || return 0
  printf '\nbox=%s-room\nparent=%s\nclass=%s\n' "$2" "$1" "$5"
  printf '\nbox=%s-place\nparent=%s-room\nclass=flex-row items-start gap-2 bg-tile rounded-inner px-3 py-2.5\n' "$2" "$2"
  printf '\nicon=%s-gear\nparent=%s-place\nclass=size-4 shrink-0 text-secondary\nvalue=gearshape\n' "$2" "$2"
  printf '\ntext=%s-switch\nparent=%s-place\nclass=grow font-detail\ntitle=Turn on Openspot in System Settings › %s.\n' "$2" "$2" "$4"
}

# Prints one step: a mark of where it stands and its access in one row, and for the step it waits on, why and where its switch is.
# Takes the access, its title, its state, its number, whether it opens System Settings, its place and why.
step() {
  case "$3" in
    done) mark=checkmark.circle.fill tone=text-accent ;;
    now) mark=$4.circle.fill tone=text-accent ;;
    *) mark=$4.circle tone=text-secondary ;;
  esac
  printf '\nbox=%s\nparent=steps\nclass=gap-0\n' "$1"
  printf '\nbox=%s-head\nparent=%s\nclass=flex-row items-center gap-3\n' "$1" "$1"
  printf '\nicon=%s-mark\nparent=%s-head\nclass=size-6 shrink-0 %s\nvalue=%s\n' "$1" "$1" "$tone" "$mark"
  if [ "$3" = now ]; then
    printf '\ntext=%s-words\nparent=%s-head\nclass=grow\ntitle=%s\n' "$1" "$1" "$2"
    printf '\ntext=%s-why\nparent=%s\nclass=pl-9 font-detail text-secondary\ntitle=%s\n' "$1" "$1" "$7"
    place "$1" "$1" "$5" "$6" 'pl-9 pt-2'
  else
    printf '\ntext=%s-words\nparent=%s-head\nclass=grow text-secondary\ntitle=%s\n' "$1" "$1" "$2"
  fi
}

# Prints the ask in the words of macOS's own question: what the spot would like to do, why, each step when there are
# several, then Allow, or Quit & Reopen for a step that needs Openspot to start again, and Not Now.
page() {
  grant=$(openspot access grant) || exit 1
  printf 'frame=\nclass=gap-4\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  if [ -z "$grant" ]; then
    printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=You’re all set\n'
    return
  fi
  count=$(steps | wc -l | tr -d ' ')
  printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=%s\n' "$(field ask)"
  if [ "$count" = 1 ]; then
    steps | while IFS='|' read -r id title state restart settings place why; do
      printf '\ntext=detail\nparent=head\nclass=font-lead text-secondary\ntitle=%s\n' "$why"
      [ "$settings" = true ] && printf '\nbox=note\nclass=px-1.5\n'
      place note "$id" "$settings" "$place" ''
    done
  else
    printf '\nbox=steps\nclass=gap-3 px-1.5\n'
    number=0
    steps | while IFS='|' read -r id title state restart settings place why; do
      number=$((number + 1))
      step "$id" "$title" "$state" "$number" "$settings" "$place" "$why"
    done
  fi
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
  open) exec openspot access grant --ask ;;
  restart) exec openspot app restart ;;
  later) exec openspot route close ;;
  *)
    echo 'Allow cannot do that.' >&2
    exit 1
    ;;
esac
