# Prints one line for each battery of each connected device: its name, the part, then the level.
levels() {
  system_profiler SPBluetoothDataType 2>/dev/null | awk '
    /^      Connected:/ { on = 1; next }
    /^      [^ ]/ { on = 0 }
    on && /^          [^ ]/ { name = $0; sub(/^ +/, "", name); sub(/:$/, "", name); sub(/^.*’s /, "", name) }
    on && /Battery Level:/ {
      part = $0; sub(/^ +/, "", part); sub(/ ?Battery Level:.*/, "", part)
      level = $NF; sub("%", "", level)
      printf "%s\t%s\t%s\n", name, part, level
    }'
}

# Prints the lowest level of the lines of `levels` on stdin, but a case's, with the name of its device.
lowest() {
  awk -F'\t' '
  $2 != "Case" && (low == "" || $3 + 0 < low + 0) { low = $3; name = $1 }
  END {
    if (low == "") { printf "number=devices\ntitle=Devices\ndetail=No devices\ndisplay=–\nvalue=0\nmax=100\n"; exit }
    printf "number=devices\ntitle=Devices\ndetail=%s\nvalue=%d\nmax=100\nunit=%%\ncolor=%s\n", name, low, (low <= 20 ? "bad" : "")
  }'
}

# Prints the device with the lowest battery, and keeps the level of each device for its rows. A device that connects
# reads them again, and so does a show after 5 minutes, since the Bluetooth report takes a second.
devices() {
  again=
  if [ "$event" = openspot.device.connect ] || [ ! -f "$data/devices.number" ]; then again=1
  elif [ "$event" = show ] && [ $(($(/bin/date +%s) - $(/usr/bin/stat -f %m "$data/devices.number"))) -ge 300 ]; then again=1
  fi
  if [ -n "$again" ]; then
    levels | openspot_keep "$data/devices.levels"
    kept devices.levels | lowest | openspot_keep "$data/devices.number"
  fi
  kept devices.number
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
    printf "device-%d\t%s%s\t\t%s\tparent=device-list\taction=bluetooth\tpress=Bluetooth Settings\t\001number=device-%d-level\tparent=device-%d\tvalue=%d\tmax=100\tvariant=ring\tunit=%%\t%s\n", NR, $1, ($2 == "" ? "" : ", " tolower($2)), symbol($1, $2), NR, NR, $3, ($3 <= 20 ? "color=bad" : "")
  }')
  printf '%s\n' "$rows" | openspot_items | /usr/bin/awk '{ gsub(/\001/, "\n"); print }'
}
