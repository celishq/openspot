#!/bin/sh
. "$OPENSPOT_SH"
data=$OPENSPOT_DATA
here=$(dirname "$0")
for part in "$here"/gauges/*.sh "$here"/apps/*.sh; do . "$part"; done

# Prints the number block on stdin inside the gauges twice: as a ring with the classes $1, and as a bar with the
# classes $2, named with -bar after it. Each place shows one of them, and the menu bar neither. The lines of $3 go to the
# ring alone, which the sheet shows.
gauge() {
  extra="${3-}" /usr/bin/awk -v ring="$1" -v bar="$2" '
    NF { lines[++count] = $0 }
    END {
      for (i = 1; i <= count; i++) { print lines[i]; if (i == 1) { print "parent=gauges"; print "variant=ring"; print "class=" ring " menubar:hidden"; if (ENVIRON["extra"] != "") print ENVIRON["extra"] } }
      print ""
      for (i = 1; i <= count; i++) {
        line = lines[i]
        if (i == 1) sub(/$/, "-bar", line)
        print line
        if (i == 1) { print "parent=gauges"; print "variant=bar"; print "class=" bar " menubar:hidden" }
      }
    }'
}

# Prints the number blocks on stdin, the rings before the bars.
rings_first() {
  /usr/bin/awk -v RS= '/\nvariant=ring\n/ { printf "%s\n\n", $0; next } { bars = bars $0 "\n\n" } END { printf "%s", bars }'
}

# Prints the text kept in file $1 of the data folder, or nothing.
kept() {
  [ -f "$data/$1" ] && /bin/cat "$data/$1"
}

# Prints the text of the menu bar: the CPU, the memory and the battery of the number blocks on stdin, with the worst
# tone of them, and no battery on a Mac that has none.
bar() {
  awk -F= '
    /^number=/ { id = $2 }
    /^value=/ { value[id] = $2 }
    /^display=/ { shown[id] = $2 }
    /^color=/ && $2 != "" { if ($2 == "bad" || tone == "") tone = $2 }
    END {
      title = sprintf("CPU %d%%  Mem %d%%", value["cpu"], value["memory"])
      if (shown["battery"] != "–") title = title sprintf("  Bat %d%%", value["battery"])
      printf "text=bar\nclass=hidden menubar:flex\nvalue=%s\ncolor=%s\n", title, tone
    }'
}

# Answers each call. The first sheet lists your apps, and a press ticks one. The sheet of the devices opens the Bluetooth
# settings. Every other read draws the card and the sheet. An open of the panel, or a read after a pause, starts anew: it
# sorts the apps and takes their marks off.
main() {
  event=$1
  case $event in
    show | openspot.system.load | openspot.power.change | openspot.device.connect | openspot.disk.mount) ;;
    press) tick_app "$(value openspot.item.data.app)"; return 0 ;;
    untick) rm -f "$data/marks"; return 0 ;;
    kill) value openspot.item.data.app | kill_apps; return 0 ;;
    sort)
      value openspot.item.data.by | openspot_keep "$data/sort"
      rm -f "$data/order"
      return 0
      ;;
    bluetooth) open "x-apple.systempreferences:com.apple.BluetoothSettings"; return 0 ;;
    *) return 0 ;;
  esac
  if [ "$(value openspot.route)" = devices ]; then
    devices > /dev/null
    printf 'frame=\n\nbox=list\nrole=list\nrecents=false\n'
    device_rows
    return 0
  fi
  if paused; then rm -f "$data/history" "$data/order" "$data/marks"
  elif [ "$(value openspot.event)" = openspot.panel.open ]; then rm -f "$data/order" "$data/marks"
  fi
  read_apps
  read_order
  printf 'frame=\nclass=gap-inner\n\nbox=gauges\nclass=grid grid-cols-5 gap-inner wide:grow square:grow strip:grow large:grow wide:flex-row wide:justify-between square:grid-cols-2 strip:grid-cols-2 large:grid-cols-2\n\n'
  charge=$(battery)
  use=$(cpu)
  held=$(memory)
  {
    printf '%s\n' "$use" | gauge 'sheet:h-20 wide:aspect-square large:hidden strip:hidden' 'hidden large:flex strip:flex' "$(printf 'selectable=true\naction=sort\ndata.by=cpu\nclose=false')"
    printf '\n'
    printf '%s\n' "$held" | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex' "$(printf 'selectable=true\naction=sort\ndata.by=memory\nclose=false')"
    printf '\n'
    devices | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex' "$(printf 'selectable=true\naction=route push devices --title Devices\nclose=false')"
    printf '\n'
    printf '%s\n' "$charge" | gauge 'sheet:h-20 wide:aspect-square large:row-span-4 strip:hidden' 'hidden strip:flex'
    printf '\n'
    disk | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  } | rings_first
  printf '%s\n\n%s\n\n%s\n' "$charge" "$use" "$held" | bar
  printf '\nbox=list\nrole=list\nrecents=false\nclass=card:hidden\n'
  if [ "$(sorted_by)" = cpu ]; then head="Apps by CPU" other=Memory by=memory; else head="Apps by Memory · Swap $(swap)" other=CPU by=cpu; fi
  openspot_group apps "$head" list
  app_rows
  printf '\nbutton=sort\ntitle=Sort by %s\ndata.by=%s\nicon=arrow.up.arrow.down\nscope=spot\nshortcut=cmd+s\nclose=false\n' "$other" "$by"
}

openspot_serve main "$@"
