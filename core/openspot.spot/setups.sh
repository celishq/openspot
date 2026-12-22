#!/bin/sh
. "$OPENSPOT_SH"

# The setups, with the one in use checked, or a short guide while there is none. Return switches to a setup. The one in use
# can't be deleted, so its row hides Move to Trash. When a spot that the switch would stop is running, a page asks first.

# Prints the button that opens the form of a new setup, in the box $1 when it is given.
new_button() {
  printf '\nbutton=new\ntitle=New Setup\nclass=bg-accent\nshortcut=cmd+return\nclose=false\naction=route push new --title "New Setup"\n'
  [ -z "${1-}" ] || openspot_kv parent "$1"
}

# Prints one act of the guide: its id, its symbol and its words.
step() {
  printf '\nbox=%s\nparent=steps\nclass=flex-row items-center gap-3\n' "$1"
  printf '\npicture=%s-icon\nparent=%s\nclass=size-4 shrink-0 text-accent\nvalue=%s\n' "$1" "$1" "$2"
  printf '\ntext=%s-words\nparent=%s\nclass=grow\nvalue=%s\n' "$1" "$1" "$3"
}

guide() {
  printf 'frame=\nclass=gap-0\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  printf '\ntext=title\nparent=head\nclass=font-heading\nvalue=A panel for each part of your day\n'
  printf '\nbox=steps\nclass=gap-3 px-1.5 pt-4\n'
  step make square.on.square 'Make one for Work, one for home'
  step switch arrow.left.arrow.right 'Switch spots and settings at once'
  step share square.and.arrow.up 'Share a setup as a file'
  printf '\nbox=end\nclass=gap-inner pt-4\n'
  new_button end
}

list() {
  setups=$(openspot setup list) || exit 1
  [ -n "$setups" ] || { guide; return; }
  printf 'frame=\nclass=gap-section\n'
  openspot_kv detail "$(printf '%s\n' "$setups" | in_use)"
  printf '\ntext=about\nclass=text-secondary px-1.5\nvalue=Each setup keeps its own panel, spots and settings.\n'
  printf '\nbox=list\nrole=list\nrecents=false\n\nbutton=press\nparent=list\ntitle=Switch\nclose=false\n\n'
  printf 'button=rename\nparent=list\ntitle=Rename\nclose=false\n\n'
  printf 'button=share\nparent=list\ntitle=Share\nclose=false\n\nbutton=get\nparent=list\ntitle=Get Missing Spots\nwait=Getting…\nclose=false\n\n'
  printf 'button=clean\nparent=list\ntitle=Remove Missing Spots\nconfirm=Removing the missing spots from the setup.\nclose=false\n\n'
  printf 'button=delete\nparent=list\ntitle=Move to Trash\nshortcut=cmd+backspace\nconfirm=Moving the setup to the Trash.\nclose=false\n'
  printf '%s\n' "$setups" | awk 'BEGIN { RS = ""; FS = "\n" }
    /^item=/ {
      used = 0; missing = 0; name = substr($1, 6)
      for (i = 2; i <= NF; i++) { if ($i == "used=true") used = 1; if ($i ~ /^missing=/) missing++ }
      printf "\nitem=%s\nparent=list\ntitle=%s\nicon=square.on.square\n", name, name
      if (missing) printf "detail=%d %s missing\n", missing, (missing == 1 ? "spot" : "spots")
      else printf "hides=get\nhides=clean\n"
      if (used) printf "checked=true\nhides=delete\n" }'
  new_button
}

# Prints the name of the setup in use, of the records on stdin.
in_use() {
  awk '/^item=/ { item = substr($0, 6) } /^used=true/ { print item; exit }'
}

# Prints the name of the setup in use.
used() {
  openspot setup list | in_use
}

# Runs `openspot setup` with the words after $3, which switches to setup $2 by the way $1: use, copy or empty. When a
# running spot holds the switch, it asks on the page `ask:<way>:<name>:<why>`, pushed with the flag $3. Any other failure
# is left in said.
switch() {
  way=$1 name=$2 flag=$3
  shift 3
  said=$(openspot setup "$@" 2>&1) && return 0
  case "$said" in
    *' --yes`'*)
      openspot route push "ask:$way:$name:${said%% Run \`*}" --title "$name" ${flag:+"$flag"}
      exit
      ;;
  esac
  return 1
}

new() {
  printf 'form=create\ntitle=New Setup\n\nfield=name\ntitle=Name\nplaceholder=Work\nrequired=true\n'
  printf '\nfield=start\ntype=choice\ntitle=Start with\nvalue=copy\n'
  printf '\noption=copy\nparent=start\ntitle=A copy of this setup\n\noption=empty\nparent=start\ntitle=None of the spots you added\n'
  printf '\nbutton=create\ntitle=Create\n'
}

# Prints the form that renames setup $1.
renamed() {
  printf 'form=rename\n'
  openspot_kv title "Rename $1"
  printf '\nfield=name\ntitle=Name\nrequired=true\n'
  openspot_kv value "$1"
}

# The spots that go into the file of setup $1, each with a switch that leaves it out.
sent() {
  spots=$(openspot setup share "$1" --dry-run) || exit 1
  printf 'frame=\nclass=gap-section\n'
  openspot_kv title "Share $1"
  printf '\ntext=leaves\nclass=text-secondary px-1.5\nvalue=%s\n' 'The file leaves out your settings, secrets and data. Check the spots you made for secrets.'
  printf '\nbox=spots\nclass=gap-inner\n'
  printf '%s\n' "$spots" | openspot_rows item title | while IFS="$(printf '\t')" read -r id title; do
    [ -n "$id" ] || continue
    printf '\nfield=%s\nparent=spots\ntype=bool\naction=keep\n' "$id"
    openspot_kv title "$title"
    if [ "$(value "input.$id")" = false ]; then echo 'value=false'; else echo 'value=true'; fi
  done
  printf '\nbutton=send\ntitle=Choose Folder…\nclass=bg-accent\nshortcut=cmd+return\nwait=Signing…\nclose=false\n'
}

# Says which spot a switch stops, with a button that switches anyway.
asked() {
  printf 'frame=\nclass=gap-section\n\ntext=running\nclass=px-1.5\n'
  openspot_kv value "$1"
  printf '\nbutton=stop\ntitle=Switch Anyway\nclass=bg-accent\nshortcut=cmd+return\nclose=false\n'
}

route=$(value openspot.route)
setup=$(value openspot.item)
case "$1" in
  show)
    case "$route" in
      new) new ;;
      rename:*) renamed "${route#rename:}" ;;
      share:*) sent "${route#share:}" ;;
      ask:*) asked "${route#ask:*:*:}" ;;
      *) list ;;
    esac
    ;;
  press)
    switch use "$setup" '' use "$setup" || { printf '%s\n' "$said" >&2; exit 1; }
    list
    ;;
  stop)
    ask=${route#ask:}
    way=${ask%%:*}
    name=${ask#*:}
    name=${name%%:*}
    case "$way" in
      use) set -- use "$name" ;;
      copy) set -- new "$name" ;;
      empty) set -- new "$name" --empty ;;
    esac
    openspot setup "$@" --yes >/dev/null || exit 1
    openspot route back
    openspot select "$(used)"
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
    if [ "$(value input.start)" = empty ]; then way=empty; else way=copy; fi
    set -- new "$name"
    [ "$way" = copy ] || set -- "$@" --empty
    if switch "$way" "$name" --replace "$@"; then
      openspot route back
      openspot select "$(used)"
    else
      openspot_kv error "$said"
    fi
    ;;
  rename)
    name=$(value input.name)
    if [ -z "$name" ]; then
      openspot route push "rename:$setup" --title "Rename $setup"
      exit
    fi
    if said=$(openspot setup rename "${route#rename:}" "$name" 2>&1); then
      name=${said#"Renamed the setup ${route#rename:} to "}
      openspot route back
      openspot select "${name%.}"
    else
      openspot_kv error "$said"
    fi
    ;;
  keep) sent "${route#share:}" ;;
  share) openspot route push "share:$setup" --title "$setup" ;;
  send)
    name=${route#share:}
    set --
    for spot in $(openspot setup share "$name" --dry-run | sed -n 's/^item=//p'); do
      [ "$(value "input.$spot")" = false ] && set -- "$@" --without "$spot"
    done
    folder=$(openspot folder pick) || exit 1
    [ -n "$folder" ] || exit 0
    openspot setup share "$name" "$folder" "$@" >/dev/null || exit 1
    openspot notify "Shared $name. Its file is in $(basename "$folder")."
    openspot route back
    ;;
  get)
    said=$(openspot spot add 2>&1)
    if openspot setup list | awk -v name="$setup" 'BEGIN { RS = ""; FS = "\n" } $1 == "item=" name && /\nmissing=/ { found = 1 } END { exit !found }'; then
      printf 'Some spots are gone from where you got them. Choose Remove Missing Spots, or find them in the Store. %s\n' "$(printf '%s' "$said" | tail -1)" >&2
      exit 1
    fi
    list
    ;;
  clean)
    said=$(openspot setup clean "$setup") || exit 1
    openspot notify "$said"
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
