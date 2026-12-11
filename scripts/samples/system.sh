#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/system-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/data" "$out"
tool() {
  printf '#!/bin/sh\n%s\n' "$2" > "$work/bin/$1"
  chmod +x "$work/bin/$1"
}
tool pmset "printf '%s\n' ' -InternalBattery-0 (id=1)	84%; discharging; 3:12 remaining present: true'"
tool system_profiler "printf '%s\n' 'Bluetooth:' '      Connected:' '          AirPods Pro:' '              Left Battery Level: 72%' '              Right Battery Level: 75%' '              Case Battery Level: 40%' '      Not Connected:'"
tool df "printf '%s\n' 'Filesystem 1024-blocks Used Available' '/dev/disk3s5 1032000000 600000000 432013312'"
tool sysctl "printf '%s\n' 'total = 2048.00M  used = 512.00M  free = 1536.00M  (encrypted)'"
tool ps 'case "$*" in
  *pcpu*) printf "%s\n" "38.2 Xcode" "12.5 Safari" "4.1 Music" ;;
  *rss*) printf "%s\n" "2457600 Xcode" "1228800 Safari" "409600 Mail" ;;
esac'
sample() {
  rm -rf "$work/data" && mkdir -p "$work/data"
  printf 'input.openspot.cpu=23\ninput.openspot.memory=61\n' |
    PATH="$work/bin:/usr/bin:/bin" OPENSPOT_SH="$root/app/Shell/openspot.sh" OPENSPOT_DATA="$work/data" \
    sh "$root/store/system.spot/system.sh" openspot.system.load > "$out/$1.frame"
}
sample 1-a-busy-day
tool pmset "printf '%s\n' ' -InternalBattery-0 (id=1)	14%; discharging; 0:41 remaining present: true'"
sample 2-low-battery
