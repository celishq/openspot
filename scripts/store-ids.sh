store_ids() {
  folder=$1
  shift
  if [ $# = 0 ]; then
    for spot in "$folder"/*.spot; do basename "$spot" .spot; done
    return
  fi
  for id; do
    [ -d "$folder/$id.spot" ] || { echo "The store has no spot $id."; return 1; }
  done
  printf '%s\n' "$@"
}
