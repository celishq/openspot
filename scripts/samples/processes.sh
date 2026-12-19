#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/processes-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/data" "$out"
tool() {
  printf '#!/bin/sh\n%s\n' "$2" > "$work/bin/$1"
  chmod +x "$work/bin/$1"
}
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
  [ -z "$2" ] || printf 'ticked\t%s\n' "node@~/Developer/site" /Applications/Xcode.app > "$work/data/marks"
  [ -z "$3" ] || printf '%s\n' "$3" > "$work/data/sort"
  touch "$work/data/apps"
  printf 'input.openspot.cpu=23\ninput.openspot.memory=61\n' |
    HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" OPENSPOT_SH="$root/app/Shell/openspot.sh" OPENSPOT_DATA="$work/data" \
    sh "$root/store/processes.spot/processes.sh" openspot.system.load > "$out/$1.frame"
}
sample 1-a-busy-day ticked ""
sample 2-by-memory "" memory
