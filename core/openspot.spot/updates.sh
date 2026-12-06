#!/bin/sh
status=$(openspot app status) || exit 1
version= ready=
while IFS='=' read -r key value; do
  case $key in
    version) version=$value ;;
    update) ready=$value ;;
  esac
done <<EOF2
$status
EOF2

case "$1" in
  show | openspot.app.launch | openspot.app.update)
    if [ -z "$ready" ]; then
      printf 'frame=\ntitle=Updates\ndetail=%s\nshown=false\n' "$version"
    else
      printf 'frame=\ntitle=Restart\ndetail=Update %s\nshown=true\n' "$ready"
    fi
    ;;
  update)
    if [ -z "$ready" ]; then
      exec openspot update check
    fi
    exec openspot update install
    ;;
esac
