#!/bin/sh
. "$OPENSPOT_SH"
data=$OPENSPOT_DATA
here=$(dirname "$0")
. "$here/system/battery.sh"
. "$here/system/devices.sh"
. "$here/system/disk.sh"
. "$here/system/processes.sh"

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

# Prints the text kept in file $1 of the data folder, or nothing.
kept() {
  [ -f "$data/$1" ] && /bin/cat "$data/$1"
}

# Prints the use of all cores. The load that Openspot measures every 5 seconds gives it, and a read with no load
# measures it now.
cpu() {
  now=$(value openspot.cpu)
  [ -n "$now" ] || now=$(ps -A -o %cpu= | LC_ALL=C awk -v cores="$(/usr/sbin/sysctl -n hw.ncpu)" '{ sum += $1 } END { print int(sum / cores) }')
  printf 'number=cpu\ntitle=CPU\nmax=100\nunit=%%\nvalue=%s\n' "$now"
}

# Prints the memory in use, as a percent, with a tone when little is left. The load gives it, and a read
# with no load measures it now.
memory() {
  used=$(value openspot.memory)
  [ -n "$used" ] || used=$((100 - $(/usr/sbin/sysctl -n kern.memorystatus_level)))
  if [ "$used" -ge 95 ]; then detail="Almost full" tone=bad
  elif [ "$used" -ge 85 ]; then detail="Little left" tone=warn
  else detail= tone=
  fi
  printf 'number=memory\ntitle=Memory\nvalue=%s\nmax=100\nunit=%%\ndetail=%s\ncolor=%s\n' "$used" "$detail" "$tone"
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

# Prints a row for each device and each part of it, such as the case of AirPods, with its level as a ring.
device_rows() {
  [ -s "$data/devices.levels" ] || return 0
  rows=$(kept devices.levels | awk -F'\t' '
  function symbol(name, part) {
    if (name ~ /AirPods Max/) return "airpodsmax"
    if (name ~ /AirPods Pro/) return part == "Case" ? "airpodspro.chargingcase.wireless" : part == "" ? "airpodspro" : "airpodpro." tolower(part)
    if (name ~ /AirPods/) return part == "Case" ? "airpods.chargingcase" : part == "" ? "airpods" : "airpod." tolower(part)
    if (name ~ /Keyboard/) return "keyboard"
    if (name ~ /Mouse/) return "magicmouse"
    return "headphones"
  }
  NF {
    printf "device-%d\t%s%s\t\t%s\tparent=list\tpress=Bluetooth Settings\t\001number=device-%d-level\tparent=device-%d\tvalue=%d\tmax=100\tvariant=ring\tunit=%%\t%s\n", NR, $1, ($2 == "" ? "" : ", " tolower($2)), symbol($1, $2), NR, NR, $3, ($3 <= 20 ? "color=bad" : "")
  }')
  printf '%s\n' "$rows" | openspot_items | /usr/bin/awk '{ gsub(/\001/, "\n"); print }'
}

# Prints the swap in use.
swap() {
  sysctl -n vm.swapusage | awk '{ mb = $6 + 0; print (mb >= 1024 ? sprintf("%.1f GB", mb / 1024) : sprintf("%d MB", mb)) }'
}

# Answers each call. The first sheet lists your apps, and a press ticks one. The sheet of the devices opens the Bluetooth
# settings. Every other read draws the card and the sheet. The read after a press comes as an open of the sheet too, so the
# first act after the panel opens holds the order until it opens again.
main() {
  event=$1
  case $event in press | kill | untick) : > "$data/acted" ;; esac
  case $event in
    show | openspot.system.load | openspot.power.change | openspot.device.connect | openspot.disk.mount) ;;
    press)
      case $(value openspot.item) in
        device-*) open "x-apple.systempreferences:com.apple.BluetoothSettings" ;;
        *) openspot_toggle "$data/ticks" "$(value openspot.item.data.app)" ;;
      esac
      return 0
      ;;
    kill)
      { value app; value openspot.item.data.app; } | grep . | kill_apps
      return 0
      ;;
    untick)
      : > "$data/ticks"
      return 0
      ;;
    sort | sort-cpu | sort-memory)
      case $event in
        sort-cpu) next=cpu ;;
        sort-memory) next=memory ;;
        *) [ "$(sorted_by)" = cpu ] && next=memory || next=cpu ;;
      esac
      printf '%s\n' "$next" | openspot_keep "$data/sort"
      rm -f "$data/order"
      return 0
      ;;
    *) return 0 ;;
  esac
  if [ "$(value openspot.route)" = devices ]; then
    devices > /dev/null
    printf 'frame=\n\nbox=list\nrole=list\nrecents=false\n'
    device_rows
    return 0
  fi
  again=
  case $(value openspot.event) in
    openspot.panel.open) again=1; rm -f "$data/ticks" "$data/alive" "$data/acted" ;;
    openspot.sheet.open) [ -f "$data/acted" ] || again=1 ;;
  esac
  read_processes
  read_order "$again"
  printf 'frame=\nclass=gap-inner\n\nbox=gauges\nclass=grid grid-cols-5 gap-inner wide:grow square:grow strip:grow large:grow wide:flex-row wide:justify-between square:grid-cols-2 strip:grid-cols-2 large:grid-cols-2\n\n'
  charge=$(battery)
  use=$(cpu)
  held=$(memory)
  cpu_gauge=$(printf '%s\n' "$use" | gauge 'sheet:h-20 wide:aspect-square large:hidden strip:hidden' 'hidden large:flex strip:flex' "$(printf 'selectable=true\naction=sort-cpu\nclose=false')")
  battery_gauge=$(printf '%s\n' "$charge" | gauge 'sheet:h-20 wide:aspect-square large:row-span-4 strip:hidden' 'hidden strip:flex')
  printf '%s\n\n%s\n' "$cpu_gauge" "$battery_gauge" | /usr/bin/awk -v RS= '{ block[NR] = $0 } END { printf "%s\n\n%s\n\n%s\n\n%s\n\n", block[1], block[3], block[2], block[4] }'
  printf '%s\n' "$held" | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex' "$(printf 'selectable=true\naction=sort-memory\nclose=false')"
  printf '\n'
  devices | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex' "$(printf 'selectable=true\naction=route push devices --title Devices\nclose=false')"
  printf '\n'
  disk | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  printf '\n'
  printf '%s\n\n%s\n\n%s\n' "$charge" "$use" "$held" | bar
  printf '\nbox=list\nrole=list\nrecents=false\nclass=card:hidden\n'
  if [ "$(sorted_by)" = cpu ]; then head="Apps by CPU" other="Sort by Memory"; else head="Apps by Memory · Swap $(swap)" other="Sort by CPU"; fi
  openspot_group apps "$head" list
  app_rows
  printf '\nbutton=sort\ntitle=%s\nicon=arrow.up.arrow.down\nscope=spot\nshortcut=cmd+s\nclose=false\n' "$other"
}

openspot_serve main "$@"
