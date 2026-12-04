#!/bin/sh

# Prints the value of a key in the first block of the grant.
field() {
  printf '%s\n' "$grant" | awk -v key="$1=" 'NF == 0 { exit } index($0, key) == 1 { print substr($0, length(key) + 1); exit }'
}

# Prints a line `access|title|state|restart|place|why` for each step of the grant.
steps() {
  printf '%s\n' "$grant" | awk '
    function out() { if (item != "" && item != "grant") print item "|" f["title"] "|" f["state"] "|" f["restart"] "|" f["place"] "|" f["why"] }
    NF == 0 { out(); item = ""; split("", f); next }
    { i = index($0, "="); k = substr($0, 1, i - 1); v = substr($0, i + 1) }
    k == "item" { item = v; next } { f[k] = v }
    END { out() }'
}

# Prints one step: a mark of where it stands, its access, and for the step it waits on, why and where its switch is.
# Takes the access, its title, its state, its number, its place and why.
step() {
  case "$3" in
    done) mark=checkmark.circle.fill tone=text-accent ;;
    now) mark=$4.circle.fill tone=text-accent ;;
    *) mark=$4.circle tone=text-secondary ;;
  esac
  printf '\nbox=%s\nparent=steps\nclass=flex-row items-start gap-3\n' "$1"
  printf '\nicon=%s-mark\nparent=%s\nclass=size-6 shrink-0 %s\nvalue=%s\n' "$1" "$1" "$tone" "$mark"
  if [ "$3" = now ]; then
    printf '\ntext=%s-words\nparent=%s\nclass=grow\ntitle=%s\ndetail=%s\n' "$1" "$1" "$2" "$6"
    printf '\ntext=%s-place\nparent=steps\nclass=pl-9 font-detail text-secondary\ntitle=System Settings › %s\n' "$1" "$5"
  else
    printf '\ntext=%s-words\nparent=%s\nclass=grow text-secondary\ntitle=%s\n' "$1" "$1" "$2"
  fi
}

# Prints the ask: whose it is, each step, then the button that does the step and Not now.
page() {
  grant=$(openspot access grant) || exit 1
  printf 'frame=\nclass=gap-0\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  if [ -z "$grant" ]; then
    printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=Openspot has what it needs\n'
    return
  fi
  name=$(field title)
  count=$(steps | wc -l | tr -d ' ')
  printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=%s needs your OK\n' "${name:-Openspot}"
  if [ "$count" = 1 ]; then
    lead='macOS asks you to turn on Openspot once. This moves on by itself.'
  else
    lead='macOS asks you to turn on Openspot once for each. This moves on by itself.'
  fi
  printf '\ntext=detail\nparent=head\nclass=font-lead text-secondary\ntitle=%s\n' "$lead"
  printf '\nbox=steps\nclass=grow gap-3 px-1.5 pt-4\n'
  number=0
  steps | while IFS='|' read -r id title state restart place why; do
    number=$((number + 1))
    step "$id" "$title" "$state" "$number" "$place" "$why"
  done
  printf '\nbox=end\nclass=gap-part pt-4\n'
  if steps | grep -q '^[^|]*|[^|]*|now|true|'; then
    printf '\nbutton=restart\nparent=end\ntitle=Restart Openspot\nclass=bg-accent\nclose=false\n'
  else
    printf '\nbutton=open\nparent=end\ntitle=Open System Settings\nclass=bg-accent\nclose=false\n'
  fi
  printf '\nbutton=later\nparent=end\ntitle=Not now\nshortcut=escape\nclose=false\n'
}

case "$1" in
  show) page ;;
  open) exec openspot access grant --ask ;;
  restart) exec openspot app restart ;;
  later)
    openspot access grant --end || exit 1
    exec openspot route close
    ;;
  *)
    echo 'Allow cannot do that.' >&2
    exit 1
    ;;
esac
