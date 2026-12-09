#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/agenda-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/data" "$out"
cat > "$work/bin/openspot" <<TOOL
#!/bin/sh
case "\$1 \$2" in
  "calendar events") cat "$work/data/events" ;;
  "reminders due") cat "$work/data/reminders" ;;
esac
TOOL
printf '#!/bin/sh\nexec /bin/date -r %s "$@"\n' "$(TZ=UTC /bin/date -j -f '%Y-%m-%dT%H:%M' 2026-11-18T09:35 +%s)" > "$work/bin/date"
chmod +x "$work/bin/openspot" "$work/bin/date"

sample() {
  printf '%s' "$2" > "$work/data/events"
  printf '%s' "$3" > "$work/data/reminders"
  printf '' | TZ=UTC LC_ALL=C PATH="$work/bin:/usr/bin:/bin:/usr/sbin:/sbin" OPENSPOT_SH="$root/app/Shell/openspot.sh" OPENSPOT_DATA="$work/data" \
    sh "$root/store/agenda.spot/agenda.sh" show > "$out/$1.frame"
}

sample 1-a-busy-day "item=event:e0
title=Holiday
detail=All day · Home
icon=calendar
allday=true
start=2026-11-18T00:00:00+00:00
end=2026-11-19T00:00:00+00:00
color=#63DA38

item=event:e1
title=Team standup
detail=09:30–09:45 · Work
icon=video
value=true
start=2026-11-18T09:30:00+00:00
end=2026-11-18T09:45:00+00:00
color=#1BADF8
meeting=https://meet.example.com/standup

item=event:e2
title=Design review
detail=14:30–15:30 · Work
icon=video
start=2026-11-18T14:30:00+00:00
end=2026-11-18T15:30:00+00:00
color=#1BADF8
meeting=https://meet.example.com/review

item=event:e3
title=Lunch with Sam
detail=Tomorrow 12:30–13:30 · Home
icon=calendar
start=2026-11-19T12:30:00+00:00
end=2026-11-19T13:30:00+00:00
color=#63DA38

" "item=reminder:r1
title=Send the invoice
detail=Late · Yesterday 18:00 · Tasks
icon=circle
tone=bad
due=2026-11-17T18:00:00+00:00
color=#FF9500
done=false

item=reminder:r2
title=Book the dentist
detail=17:00 · Tasks
icon=circle
due=2026-11-18T17:00:00+00:00
color=#FF9500
done=false

"
sample 2-reminders-for-today "item=event:e4
title=Lunch with Sam
detail=Tomorrow 12:30–13:30 · Home
icon=calendar
start=2026-11-19T12:30:00+00:00
end=2026-11-19T13:30:00+00:00
color=#63DA38

" "item=reminder:r1
title=Send the invoice
detail=Late · Yesterday 18:00 · Tasks
icon=circle
tone=bad
due=2026-11-17T18:00:00+00:00
color=#FF9500
done=false

item=reminder:r2
title=Water the plants
detail=Today · Home
icon=circle
allday=true
due=2026-11-18T00:00:00+00:00
color=#34C759
done=false

item=reminder:r3
title=Call mom
detail=18:00 · Family
icon=circle
due=2026-11-18T18:00:00+00:00
color=#AF52DE
done=false

item=reminder:r4
title=Take pills
detail=Done · Family
icon=checkmark.circle.fill
due=2026-11-18T08:00:00+00:00
color=#AF52DE
done=true

"
sample 3-a-free-day "" ""
