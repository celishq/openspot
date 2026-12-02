#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-"$root/store/junk.spot/samples"}
work=$(mktemp -d "${TMPDIR:-/tmp}/junk-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
home="$work/home"
mkdir -p "$work/bin" "$work/data" "$home/Library/Developer/Xcode/DerivedData" "$home/Library/Developer/Xcode/iOS DeviceSupport" "$home/.npm/_cacache" "$home/Library/Caches/Homebrew"
cat > "$work/bin/openspot" <<TOOL
#!/bin/sh
case "\$1 \$2" in
  "cache get") cat "$work/data/\$3" 2>/dev/null ;;
  "cache set") cat > "$work/data/\$3" ;;
esac
TOOL
chmod +x "$work/bin/openspot"
writes="$home/Library/Developer/Xcode/DerivedData\\n$home/Library/Developer/Xcode/iOS DeviceSupport\\n$home/.npm/_cacache\\n$home/Library/Caches/Homebrew"
at=$(($(date +%s) - 7200))
rows="row	xcode-builds	25480396	14
row	ios-support	8493465	3
row	npm	3565158	1
row	homebrew	1992294	1"

sample() {
  rm -f "$work/data/scan" "$work/data/state"
  [ -n "$2" ] && printf '%s\n' "$2" > "$work/data/scan"
  [ -n "$3" ] && printf '%s\n' "$3" > "$work/data/state"
  printf 'setting.writes=%s\nsetting.smallest=1 MB\nsetting.keep_days=7\n' "$writes" |
    HOME="$home" PATH="$work/bin:/usr/bin:/bin:/usr/sbin:/sbin" OPENSPOT_SH="$root/app/Shell/openspot.sh" OPENSPOT_DATA="$work/data" \
    sh "$root/store/junk.spot/junk.sh" show | sed "s|$home|/Users/you|g" > "$out/$1.frame"
}

mkdir -p "$out"
sample 1-a-busy-mac "at	$at
$rows" ""
sample 2-removing-old-builds "at	$at
$rows" "removing	xcode-builds	5	14	Openspot-dkqzrtvbhw"
sample 3-measuring-again "at	$at
$(printf '%s\n' "$rows" | head -n 2)" "scanning	0.412	7	17	npm cache	$home/.npm/_cacache"
sample 4-all-clean "at	$at" ""
sample 5-not-measured "" ""
