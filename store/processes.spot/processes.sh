#!/bin/sh
. "$OPENSPOT_SH"
data=$OPENSPOT_DATA
here=$(dirname "$0")
for part in "$here"/apps/*.sh; do . "$part"; done

# Prints the text kept in file $1 of the data folder, or nothing.
kept() {
  [ -f "$data/$1" ] && /bin/cat "$data/$1"
}

# Prints the app that uses the most CPU, with its share of the CPU, for the card.
busiest() {
  LC_ALL=C sort -t '	' -k5,5nr "$data/apps" | awk -F '\t' 'NR == 1 { printf "%s · %d%%", $2, $5 + 0.5; found = 1 } END { if (!found) printf "No apps" }'
}

# Prints the swap in use.
swap() {
  openspot_size "$(sysctl -n vm.swapusage | awk '{ print int($6 * 1024) }')"
}

# Answers each call. A press ticks an app. Every other read draws the card and the sheet. An open of the panel, or a read
# after a pause, starts anew: it sorts the apps and takes their marks off. A sheet opened on the page cpu or memory sorts
# by it.
main() {
  event=$1
  case $event in
    show | openspot.system.load) ;;
    press) tick_app "$(value openspot.item.data.app)"; return 0 ;;
    untick) rm -f "$data/marks"; return 0 ;;
    kill) value openspot.item.data.app | kill_apps; return 0 ;;
    sort)
      value openspot.item.data.by | openspot_keep "$data/sort"
      rm -f "$data/order"
      return 0
      ;;
    *) return 0 ;;
  esac
  if paused; then rm -f "$data/history" "$data/order" "$data/marks"
  elif [ "$(value openspot.event)" = openspot.panel.open ]; then rm -f "$data/order" "$data/marks"
  fi
  if [ "$(value openspot.event)" = openspot.sheet.open ]; then
    case $(value openspot.route) in
      cpu | memory) value openspot.route | openspot_keep "$data/sort"; rm -f "$data/order" ;;
    esac
  fi
  read_apps
  read_order
  printf 'frame=\n'
  openspot_kv detail "$(busiest)"
  printf '\nbox=list\nrole=list\nrecents=false\n'
  if [ "$(sorted_by)" = cpu ]; then head="Apps by CPU" other=Memory by=memory; else head="Apps by Memory · Swap $(swap)" other=CPU by=cpu; fi
  openspot_group apps "$head" list
  app_rows
  printf '\nbutton=sort\nclass=card:hidden\ntitle=Sort by %s\ndata.by=%s\nicon=arrow.up.arrow.down\nscope=spot\nshortcut=cmd+s\nclose=false\n' "$other" "$by"
}

openspot_serve main "$@"
