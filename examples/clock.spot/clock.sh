#!/bin/sh
. "$OPENSPOT_SH"
zone=Asia/Tokyo
city=$(printf '%s' "${zone##*/}" | tr _ ' ')

# Prints the time in the zone, with the city below it.
now() {
  printf 'frame=\nclass=gap-inner\n\ntext=time\nclass=menubar:flex\nvalue=%s\n\ntext=city\nclass=font-detail text-secondary\nvalue=%s' "$(TZ=$zone date +%H:%M)" "$city"
}

# Prints the time again each time a new minute starts.
tick() {
  while sleep $((60 - $(date +%-S))); do
    printf '%s\n---\n' "$(now)"
  done
}

main() {
  case "$1" in
    show | openspot.app.launch) now ;;
  esac
}

tick &
ticker=$!
trap 'pkill -P "$ticker"; kill "$ticker"' EXIT
trap 'exit' TERM
openspot_serve main "$@"
