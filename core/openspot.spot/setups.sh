#!/bin/sh
. "$OPENSPOT_SH"

# The setups, with the one in use checked. Return switches to a setup. The one in use can't be deleted, so its row hides
# Move to Trash. When a spot that the switch would stop is running, the page `ask:<name>` asks first.

list() {
  setups=$(openspot setup list) || exit 1
  printf '%s\n' "$setups" | awk '/^used=true/ { print "detail=" item "\n"; exit } { item = substr($0, index($0, "=") + 1) }'
  printf 'box=list\nrole=list\nrecents=false\n\nbutton=press\ntitle=Switch\nclose=false\n\n'
  printf 'button=rename\ntitle=Rename\nclose=false\n\n'
  printf 'button=delete\ntitle=Move to Trash\nshortcut=cmd+backspace\nconfirm=Moving the setup to the Trash.\nclose=false\n'
  printf '%s\n' "$setups" | awk 'BEGIN { RS = ""; FS = "\n" }
    /^item=/ {
      used = 0; missing = 0; name = substr($1, 6)
      for (i = 2; i <= NF; i++) { if ($i == "used=true") used = 1; if ($i ~ /^missing=/) missing++ }
      printf "\nitem=%s\ntitle=%s\nicon=square.on.square\n", name, name
      if (missing) printf "detail=%d %s missing\n", missing, (missing == 1 ? "spot" : "spots")
      if (used) printf "checked=true\nhides=delete\n" }'
  printf '\nitem=openspot:new\ntitle=New Setup…\ndetail=Copy this one, or start empty\nicon=plus\naction=route push new\nhides=rename\nhides=delete\n'
}

# Switches to setup $1. When a running spot holds the switch, it asks on a page of its own.
use() {
  if said=$(openspot setup use "$1" 2>&1); then return 0; fi
  case "$said" in
    *' --yes`'*) openspot route push "ask:$1" --title "$1" ;;
    *)
      printf '%s\n' "$said" >&2
      exit 1
      ;;
  esac
}

new() {
  printf 'form=create\ntitle=New Setup\n\nfield=name\ntitle=Name\nplaceholder=Work\nrequired=true\n'
  openspot_kv value "$(value input.name)"
  printf '\nfield=empty\ntype=bool\ntitle=Start empty\n'
  [ "$(value input.empty)" = true ] && printf 'value=true\n'
  printf '\nbutton=create\ntitle=Create\n'
}

route=$(value openspot.route)
setup=$(value openspot.item)
case "$1" in
  show)
    case "$route" in
      new) new ;;
      ask:*) printf 'frame=\nclass=gap-section\n\ntext=A spot is running, and the switch stops it.\n\nbutton=stop\ntitle=Switch Anyway\nshortcut=cmd+return\nclose=false\n' ;;
      *) list ;;
    esac
    ;;
  press) use "$setup" && list ;;
  stop)
    openspot setup use "${route#ask:}" --yes >/dev/null || exit 1
    openspot route pop
    ;;
  next)
    next=$(openspot setup list | awk '/^item=/ { names[++n] = substr($0, 6) } /^used=true/ { used = n } END { if (n > 1) print names[used % n + 1] }')
    if [ -z "$next" ]; then
      echo 'There is only one setup. Open Setups to make another.' >&2
      exit 1
    fi
    openspot setup use "$next" >/dev/null || exit 1
    openspot notify "$next"
    ;;
  create)
    name=$(value input.name)
    if [ "$(value input.empty)" = true ]; then set -- --empty; else set --; fi
    if said=$(openspot setup new "$name" "$@" 2>&1); then
      openspot route pop
    else
      new
      printf '\n'
      openspot_kv error "$said"
    fi
    ;;
  rename)
    name=$(value input.name)
    if [ -z "$name" ]; then
      printf 'form=rename\nclass=gap-inner\ntitle=Rename %s\n\nfield=name\ntitle=Name\n' "$setup"
      openspot_kv value "$setup"
      exit 0
    fi
    openspot setup rename "$setup" "$name" >/dev/null || exit 1
    openspot select "$name"
    list
    ;;
  delete)
    said=$(openspot setup delete "$setup") || exit 1
    openspot notify "$said"
    list
    ;;
  *)
    echo 'Setups cannot do that.' >&2
    exit 1
    ;;
esac
