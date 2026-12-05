# Prints the charge of the internal battery from `pmset -g batt`, with the time left and a tone when it runs low.
battery_number() {
  pmset -g batt | awk '
    /InternalBattery/ && match($0, /[0-9]+%/) { line = $0 }
    !first && /[0-9]+%/ { first = $0 }
    END {
      if (line == "") line = first
      if (line == "") { printf "number=battery\ntitle=Battery\ndisplay=–\ndetail=No battery\nicon=powerplug.fill\nvalue=0\nmax=100\n"; exit }
      $0 = line
      match($0, /[0-9]+%/)
      percent = substr($0, RSTART, RLENGTH - 1) + 0
      symbol = "battery." int((percent + 12) / 25) * 25
      detail = match($0, /[0-9]+:[0-9]+/) ? substr($0, RSTART, RLENGTH) " left" : ""
      tone = ""
      if ($0 ~ /discharging/) {
        if (percent <= 20) tone = "bad"
      } else if ($0 ~ /charging|charged/) {
        symbol = "battery.100.bolt"
        detail = "Charging"
        tone = "good"
      }
      if (percent == 100) detail = "Full"
      printf "number=battery\ntitle=Battery\nvalue=%d\nmax=100\nunit=%%\ndetail=%s\nicon=%s\ncolor=%s\n", percent, (detail == "" ? "On battery" : detail), symbol, tone
    }'
}

# Prints the battery. Each read but a load reads it again, since a change while the panel is hidden reaches no spot.
battery() {
  if [ "$event" != openspot.system.load ] || [ ! -f "$data/battery.number" ]; then
    battery_number | openspot_keep "$data/battery.number"
  fi
  kept battery.number
}
