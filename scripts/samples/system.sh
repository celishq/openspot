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
tool lsof "printf '%s\n' p61 fcwd 'n$work/home/Developer/site'"
tool ps "printf '%s\n' \\
  '11 1 31.4 1992294 3:10:00 /Applications/Xcode.app/Contents/MacOS/Xcode' \\
  '12 11 6.8 465306 3:09:00 /Applications/Xcode.app/Contents/SharedFrameworks/SourceKitService' \\
  '61 1 98.2 1258291 2:41:00 /opt/homebrew/bin/node' \\
  '21 1 12.5 819200 1-02:00:00 /System/Applications/Mail.app/Contents/MacOS/Mail' \\
  '31 1 4.1 409600 5:20:00 /System/Applications/Music.app/Contents/MacOS/Music'"
sample() {
  rm -rf "$work/data" && mkdir -p "$work/data"
  printf 'ticked\t%s\n' "node@~/Developer/site" /Applications/Xcode.app > "$work/data/marks"
  touch "$work/data/apps"
  printf 'input.openspot.cpu=23\ninput.openspot.memory=61\n' |
    HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" OPENSPOT_SH="$root/app/Shell/openspot.sh" OPENSPOT_DATA="$work/data" \
    sh "$root/store/system.spot/system.sh" openspot.system.load > "$out/$1.frame"
}
sample 1-a-busy-day
tool pmset "printf '%s\n' ' -InternalBattery-0 (id=1)	14%; discharging; 0:41 remaining present: true'"
sample 2-low-battery
