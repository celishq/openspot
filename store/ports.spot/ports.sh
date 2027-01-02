#!/bin/sh
export LC_ALL=en_US.UTF-8
. "$OPENSPOT_SH"
data=$OPENSPOT_DATA
here=$(dirname "$0")
for part in "$here"/parts/*.sh; do . "$part"; done
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT

# Tells whether the setting shows the ports of macOS.
shows_macos() {
  [ "$(value setting.macos)" = true ]
}

# Prints the card, with the ports of yours, and the sheet, which also lists those of macOS when people show them.
show() {
  read_ports
  ports_where '$kind != "macos"' < "$work/ports" > "$work/yours"
  listed=yours macos="Show macOS Ports"
  ! shows_macos || listed=ports macos="Hide macOS Ports"
  count=$(cut -f 3 "$work/yours" | uniq | grep -c .)
  printf 'frame=\n'
  if [ "$count" = 0 ]; then echo 'detail=None open'; else echo "detail=$count open"; fi
  card_rows < "$work/yours"
  if [ -s "$work/$listed" ]; then
    printf '\nbox=list\nrole=list\nrecents=false\n'
    by_group < "$work/$listed" | port_rows list
  else
    printf '\nbox=none\nrole=guide\nclass=card:hidden\ntitle=No open ports\ndetail=Start a server, and it shows here.\n'
  fi
  printf '\nbutton=macos\nclass=card:hidden\ntitle=%s\nicon=gearshape\nscope=spot\nclose=false\n' "$macos"
}

# Prints the ports that start with the digits typed after a colon, or says that none does. Without the setting, a
# port of macOS shows only by its whole number. Any other text gets no answer.
search() {
  typed=$(value openspot.query)
  typed=${typed#localhost}
  case $typed in
    :*) typed=${typed#:} ;;
    *) return 0 ;;
  esac
  case $typed in *[!0-9]* | ??????*) return 0 ;; esac
  read_ports
  hidden='$kind == "macos" && $port != typed'
  ! shows_macos || hidden=0
  ports_where "index(\$port, typed) == 1 && !($hidden)" "$typed" < "$work/ports" > "$work/found"
  if [ -s "$work/found" ]; then port_rows search < "$work/found"
  elif [ -n "$typed" ]; then printf 'item=none\ntitle=Nothing of yours listens on :%s\nicon=network\nselectable=false\n' "$typed"
  fi
}

main() {
  case $1 in
    show) show ;;
    search) search ;;
    copy-address) openspot clipboard copy --text "$(value openspot.item.data.address)" ;;
    copy-command) openspot clipboard copy --text "$(value openspot.item.data.command)" ;;
    folder) openspot open "$(value openspot.item.data.folder)" ;;
    stop) stop_port "$(value openspot.item.data.key)"; date | openspot cache set change ;;
    macos) if shows_macos; then openspot setting set macos false; else openspot setting set macos true; fi ;;
  esac
}

openspot_serve main "$@"
