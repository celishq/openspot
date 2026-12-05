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
    symbol = name ~ /AirPods/ ? "airpods" : name ~ /Keyboard/ ? "keyboard" : name ~ /Mouse/ ? "magicmouse" : "headphones"
    printf "number=devices\ntitle=Devices\ndetail=%s\nicon=%s\nvalue=%d\nmax=100\nunit=%%\ncolor=%s\n", name, symbol, low, (low <= 20 ? "bad" : "")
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
