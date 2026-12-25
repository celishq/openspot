#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/rss-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/data" "$out"
cat > "$work/bin/openspot" <<TOOL
#!/bin/sh
case "\$1 \$2" in
  "cache get") [ "\$3" != items ] || cat "$work/items" 2>/dev/null ;;
esac
TOOL
chmod +x "$work/bin/openspot"
now=$(date +%s)

post() {
  at=0
  [ "$1" = 0 ] || at=$((now - $1))
  printf '%s\t%s\t%s\t%s\t%s\t0\n' "$at" "$2" "$3" "$4" "$5" >> "$work/items"
}

sample() {
  printf 'setting.feeds=%s\n' "$2" |
    PATH="$work/bin:/usr/bin:/bin:/usr/sbin:/sbin" OPENSPOT_SH="$root/app/Shell/openspot.sh" OPENSPOT_DATA="$work/data" \
    sh "$root/store/rss.spot/rss.sh" show > "$out/$1.frame"
}

post 750 "Field Notes" "A quieter way to plan your week" https://fieldnotes.example.com/plan-your-week "Most plans fail on Wednesday. Here is a way to plan that leaves room for the day you did not see coming, with three lists and one rule."
post 4000 "Small Shops Weekly" "The bakery that runs on a spreadsheet" https://smallshops.example.com/bakery "Every loaf, every order and every oven slot lives in one shared sheet. The owner explains why she never moved to an app."
post 11000 "Tinker Blog" "Release 4.2: faster sync and dark icons" https://tinker.example.com/release-4-2 "Sync now starts in half the time, icons follow the dark look, and the old export menu is gone."
post 90000 "Rail Desk" "Why trains run late in the fall" https://raildesk.example.com/leaves "Wet leaves on the rails cut the grip of a wheel. Crews spray the track with a sand gel each night from October."
post 0 "Long Essays" "On keeping a small workshop" https://essays.example.com/workshop ""
printf '%s\n' https://smallshops.example.com/bakery https://raildesk.example.com/leaves > "$work/data/read"
sample 1-new-posts https://fieldnotes.example.com/feed.xml

cut -f 4 "$work/items" > "$work/data/read"
sample 2-all-read https://fieldnotes.example.com/feed.xml
