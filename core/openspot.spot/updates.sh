#!/bin/sh
read_status() {
  status=$(openspot app status) || exit 1
  version= found=
  while IFS='=' read -r key value; do
    case $key in
      version) version=$value ;;
      update) found=$value ;;
    esac
  done <<EOF2
$status
EOF2
}

card() {
  read_status
  if [ -z "$found" ]; then
    printf 'frame=\ntitle=Updates\ndetail=%s\nshown=false\n' "$version"
  else
    printf 'frame=\ntitle=Restart\ndetail=Update %s\nshown=true\n' "$found"
  fi
}

case "$1" in
  show | openspot.app.launch | openspot.app.update) card ;;
  update)
    read_status
    if [ -z "$found" ]; then
      exec openspot update check
    fi
    openspot update install &
    install=$!
    while kill -0 "$install" 2> /dev/null; do
      printf 'frame=\ntitle=Updating\ndetail=Openspot %s\nshown=true\n---\n' "$found"
      sleep 1
    done
    wait "$install" && exit 0
    card
    exit 1
    ;;
esac
