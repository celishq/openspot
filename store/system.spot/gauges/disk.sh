# Prints the space in use on the data volume, with the space that is free. A load keeps the last read.
disk() {
  if [ "$event" != openspot.system.load ] || [ ! -f "$data/disk.number" ]; then
    disk_number | openspot_keep "$data/disk.number"
  fi
  kept disk.number
}

# Prints the space in use on the data volume from `df -k`.
disk_number() {
  df -k /System/Volumes/Data | awk 'NR == 2 {
    used = $3 / ($3 + $4)
    printf "number=disk\ntitle=Disk\nvalue=%d\nmax=100\nunit=%%\ndetail=%d GB free\n", used * 100, $4 / 1048576
  }'
}
