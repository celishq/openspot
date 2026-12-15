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

restart() {
  printf 'frame=\ntitle=Restart\ndetail=Update %s\nshown=true\n' "$ready"
}

case "$1" in
  show | openspot.app.launch | openspot.app.update)
    if [ -z "$ready" ]; then
      printf 'frame=\ntitle=Updates\ndetail=%s\nshown=false\n' "$version"
    else
      restart
    fi
    ;;
  update)
    if [ -z "$ready" ]; then
      exec openspot update check
    fi
    openspot update install &
    install=$!
    while kill -0 "$install" 2> /dev/null; do
      printf 'frame=\ntitle=Updating\ndetail=Openspot %s\nshown=true\n---\n' "$ready"
      sleep 1
    done
    wait "$install" && exit 0
    restart
    exit 1
    ;;
esac
