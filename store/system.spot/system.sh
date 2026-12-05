#!/bin/sh
. "$OPENSPOT_SH"
data=$OPENSPOT_DATA
here=$(dirname "$0")
. "$here/system/battery.sh"
. "$here/system/devices.sh"
. "$here/system/disk.sh"

# Prints the number block on stdin inside the gauges twice: as a ring with the classes $1, and as a bar with the
# classes $2, named with -bar after it. Each place shows one of them, and the menu bar neither.
gauge() {
  /usr/bin/awk -v ring="$1" -v bar="$2" '
    NF { lines[++count] = $0 }
    END {
      for (i = 1; i <= count; i++) { print lines[i]; if (i == 1) { print "parent=gauges"; print "type=ring"; print "class=" ring " bar:hidden" } }
      print ""
      for (i = 1; i <= count; i++) {
        line = lines[i]
        if (i == 1) sub(/$/, "-bar", line)
        print line
        if (i == 1) { print "parent=gauges"; print "type=bar"; print "class=" bar " bar:hidden" }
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
  case $load in
    cpu=*) now=${load#cpu=} now=${now%% *} ;;
    *) now=$(ps -A -o %cpu= | LC_ALL=C awk -v cores="$(/usr/sbin/sysctl -n hw.ncpu)" '{ sum += $1 } END { print int(sum / cores) }') ;;
  esac
  printf 'number=cpu\ntitle=CPU\nmax=100\nunit=%%\nvalue=%s\n' "$now"
}

# Prints the memory in use, as a percent, with a tone when little is left. The load gives it, and a read
# with no load measures it now.
memory() {
  case $load in
    *memory=*) used=${load##*memory=} used=${used%% *} ;;
    *) used=$((100 - $(/usr/sbin/sysctl -n kern.memorystatus_level))) ;;
  esac
  if [ "$used" -ge 95 ]; then detail="Almost full" tone=bad
  elif [ "$used" -ge 85 ]; then detail="Little left" tone=warn
  else detail= tone=
  fi
  printf 'number=memory\ntitle=Memory\nvalue=%s\nmax=100\nunit=%%\ndetail=%s\ntone=%s\n' "$used" "$detail" "$tone"
}

# Prints the text of the menu bar: the CPU, the memory and the battery of the number blocks on stdin, with the worst
# tone of them, and no battery on a Mac that has none.
bar() {
  awk -F= '
    /^number=/ { id = $2 }
    /^value=/ { value[id] = $2 }
    /^display=/ { shown[id] = $2 }
    /^tone=/ && $2 != "" { if ($2 == "bad" || tone == "") tone = $2 }
    END {
      title = sprintf("CPU %d%%  Mem %d%%", value["cpu"], value["memory"])
      if (shown["battery"] != "–") title = title sprintf("  Bat %d%%", value["battery"])
      printf "text=bar\nclass=hidden bar:flex\ntitle=%s\ntone=%s\n", title, tone
    }'
}

# Prints a row for each device and each part of it, such as the case of AirPods, with its level as a ring.
device_rows() {
  [ -s "$data/devices.levels" ] || return 0
  printf 'box=bluetooth\nparent=list\ntitle=Devices\n'
  kept devices.levels | awk -F'\t' '
  function symbol(name, part) {
    if (name ~ /AirPods Max/) return "airpodsmax"
    if (name ~ /AirPods Pro/) return part == "Case" ? "airpodspro.chargingcase.wireless" : part == "" ? "airpodspro" : "airpodpro." tolower(part)
    if (name ~ /AirPods/) return part == "Case" ? "airpods.chargingcase" : part == "" ? "airpods" : "airpod." tolower(part)
    if (name ~ /Keyboard/) return "keyboard"
    if (name ~ /Mouse/) return "magicmouse"
    return "headphones"
  }
  NF {
    printf "device-%d\t%s%s\t\t%s\tvalue=%d\tmax=100\ttype=ring\tunit=%%\topen.title=Bluetooth Settings\tparent=bluetooth\t%s\n", NR, $1, ($2 == "" ? "" : ", " tolower($2)), symbol($1, $2), $3, ($3 <= 20 ? "tone=bad" : "")
  }' | openspot_items number
}

# Prints the three processes that use the most CPU, and the three that hold the most memory with the swap.
process_rows() {
  printf 'box=top-cpu\nparent=list\ntitle=CPU\n'
  ps -Aco pcpu=,comm= -r | head -3 | awk '{
    cpu = $1; $1 = ""; sub(/^ /, "")
    printf "cpu-%d\t%s\t\t\tvalue=%s\tunit=%%\topen.title=Activity Monitor\tparent=top-cpu\n", NR, $0, cpu
  }' | openspot_items number
  printf 'box=top-memory\nparent=list\ntitle=Memory\n\nnumber=swap\nparent=top-memory\ntitle=Swap\n%s\nopen.title=Activity Monitor\n\n' "$(sysctl -n vm.swapusage | awk '{ mb = $6 + 0; printf "value=%d\ndisplay=%s", mb, (mb >= 1024 ? sprintf("%.1f GB", mb / 1024) : sprintf("%d MB", mb)) }')"
  ps -Aco rss=,comm= -m | head -3 | awk '{
    kb = $1; $1 = ""; sub(/^ /, "")
    printf "memory-%d\t%s\t\t\tvalue=%d\tdisplay=%s\topen.title=Activity Monitor\tparent=top-memory\n", NR, $0, kb, (kb >= 1048576 ? sprintf("%.1f GB", kb / 1048576) : sprintf("%d MB", kb / 1024))
  }' | openspot_items number
}

# Answers each call: a row of a device opens the Bluetooth settings, a row of a process or the swap opens Activity
# Monitor, and every other read draws the card and the sheet.
main() {
  event=$1
  load=$(value openspot.value)
  case $event in
    show | openspot.system.load | openspot.power.change | openspot.device.connect | openspot.disk.mount) ;;
    press)
      case $(value openspot.item) in
        device-*) open "x-apple.systempreferences:com.apple.BluetoothSettings" ;;
        *) open -a "Activity Monitor" ;;
      esac
      return 0
      ;;
    *) return 0 ;;
  esac
  printf 'frame=\nclass=gap-part\nvalue=cpu\n\nbox=gauges\nclass=grid grid-cols-5 gap-part wide:grow square:grow strip:grow large:grow wide:flex-row wide:justify-between square:grid-cols-2 strip:grid-cols-2 large:grid-cols-2\n\n'
  charge=$(battery)
  use=$(cpu)
  held=$(memory)
  printf '%s\n' "$charge" | gauge 'sheet:h-20 wide:aspect-square large:row-span-4 strip:hidden' 'hidden strip:flex'
  printf '\n'
  printf '%s\n' "$use" | gauge 'sheet:h-20 wide:aspect-square large:hidden strip:hidden' 'hidden large:flex strip:flex'
  printf '\n'
  printf '%s\n' "$held" | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  printf '\n'
  devices | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  printf '\n'
  disk | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  printf '\n'
  printf '%s\n\n%s\n\n%s\n' "$charge" "$use" "$held" | bar
  printf '\nitems=list\nclass=wide:hidden square:hidden strip:hidden large:hidden\n\n'
  device_rows
  process_rows
}

openspot_serve main "$@"
