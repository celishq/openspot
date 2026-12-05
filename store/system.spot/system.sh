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
      for (i = 1; i <= count; i++) { print lines[i]; if (i == 1) { print "parent=gauges"; print "variant=ring"; print "class=" ring " menubar:hidden" } }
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
  printf 'text=bluetooth-head\nparent=list\nclass=font-section\nvalue=Devices\n\nbox=bluetooth\nparent=list\n'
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
    printf "device-%d\t%s%s\t\t%s\tparent=bluetooth\t\001number=device-%d-level\tparent=device-%d\tvalue=%d\tmax=100\tvariant=ring\tunit=%%\t%s\n", NR, $1, ($2 == "" ? "" : ", " tolower($2)), symbol($1, $2), NR, NR, $3, ($3 <= 20 ? "color=bad" : "")
  }')
  printf '%s\n' "$rows" | openspot_items | /usr/bin/awk '{ gsub(/\001/, "\n"); print }'
  printf '%s\n' "$rows" | presses "Bluetooth Settings"
}

# Prints the three processes that use the most CPU, and the three that hold the most memory with the swap.
process_rows() {
  printf 'text=top-cpu-head\nparent=list\nclass=font-section\nvalue=CPU\n\nbox=top-cpu\nparent=list\n'
  rows=$(ps -Aco pcpu=,comm= -r | head -3 | awk '{
    cpu = $1; $1 = ""; sub(/^ /, "")
    printf "cpu-%d\t%s\t\t\tvalue=%s\tunit=%%\tparent=top-cpu\n", NR, $0, cpu
  }')
  printf '%s\n' "$rows" | openspot_items number
  printf '%s\n' "$rows" | presses "Activity Monitor"
  printf 'text=top-memory-head\nparent=list\nclass=font-section\nvalue=Memory\n\nbox=top-memory\nparent=list\n\nnumber=swap\nparent=top-memory\ntitle=Swap\n%s\n\nbutton=press\nparent=swap\ntitle=Activity Monitor\n\n' "$(sysctl -n vm.swapusage | awk '{ mb = $6 + 0; printf "value=%d\ndisplay=%s", mb, (mb >= 1024 ? sprintf("%.1f GB", mb / 1024) : sprintf("%d MB", mb)) }')"
  rows=$(ps -Aco rss=,comm= -m | head -3 | awk '{
    kb = $1; $1 = ""; sub(/^ /, "")
    printf "memory-%d\t%s\t\t\tvalue=%d\tdisplay=%s\tparent=top-memory\n", NR, $0, kb, (kb >= 1048576 ? sprintf("%.1f GB", kb / 1048576) : sprintf("%d MB", kb / 1024))
  }')
  printf '%s\n' "$rows" | openspot_items number
  printf '%s\n' "$rows" | presses "Activity Monitor"
}

# Prints a button=press under each row of stdin, whose Return then says $1.
presses() {
  /usr/bin/awk -F '\t' -v title="$1" 'NF { printf "button=press\nparent=%s\ntitle=%s\n\n", $1, title }'
}

# Answers each call: a row of a device opens the Bluetooth settings, a row of a process or the swap opens Activity
# Monitor, and every other read draws the card and the sheet.
main() {
  event=$1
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
  printf 'frame=\nclass=gap-inner\n\nbox=gauges\nclass=grid grid-cols-5 gap-inner wide:grow square:grow strip:grow large:grow wide:flex-row wide:justify-between square:grid-cols-2 strip:grid-cols-2 large:grid-cols-2\n\n'
  charge=$(battery)
  use=$(cpu)
  held=$(memory)
  printf '%s\n' "$use" | gauge 'sheet:h-20 wide:aspect-square large:hidden strip:hidden' 'hidden large:flex strip:flex'
  printf '\n'
  printf '%s\n' "$charge" | gauge 'sheet:h-20 wide:aspect-square large:row-span-4 strip:hidden' 'hidden strip:flex'
  printf '\n'
  printf '%s\n' "$held" | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  printf '\n'
  devices | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  printf '\n'
  disk | gauge 'sheet:h-20 wide:hidden square:hidden strip:hidden large:hidden' 'hidden large:flex'
  printf '\n'
  printf '%s\n\n%s\n\n%s\n' "$charge" "$use" "$held" | bar
  printf '\nbox=list\nrole=list\nclass=wide:hidden square:hidden strip:hidden large:hidden\n\n'
  device_rows
  process_rows
}

openspot_serve main "$@"
