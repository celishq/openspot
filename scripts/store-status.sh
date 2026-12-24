#!/bin/sh
set -u
. "$(dirname "$0")/store-ids.sh"
. "$(dirname "$0")/spot-toml.sh"
cli=$1
store=${2:-$(dirname "$0")/../store}
shift $(($# < 2 ? $# : 2))
[ -x "$cli" ] || { echo "FAIL no openspot command at $cli."; exit 1; }
ids=$(store_ids "$store" "$@") || { echo "FAIL $ids"; exit 1; }
releases=$("$cli" store releases 2>&1) || { echo "FAIL $releases"; exit 1; }
printf '%s\n' "$releases" | grep -q '^spot=' || { echo "FAIL The Store shows no release of this Mac's account. Sign in to the account of the project in Openspot."; exit 1; }
fact() {
  printf '%s\n' "$releases" | awk -v spot="spot=$name" -v key="$1=" '
    BEGIN { RS = ""; FS = "\n" }
    $1 == spot { for (i = 2; i <= NF; i++) if (index($i, key) == 1) { print substr($i, length(key) + 1); exit } }'
}
for name in $ids; do
  spot=$store/$name.spot
  held=$(fact version)
  state=$(fact state)
  case $state in
    "") there="not in the Store" ;;
    approved) there="Store has Version $held" ;;
    *) there="Version $held is $state" ;;
  esac
  if proof=$("$cli" spot verify "$spot" 2>&1); then
    signed=$(printf '%s\n' "$proof" | sed -n 's/^Version \([0-9]*\) of .*/\1/p' | head -n 1)
    note="Version $signed"
    if [ "$signed" -gt "${held:-0}" ]; then
      status="to publish"
      note="$note · $there"
    elif [ "$signed" -lt "$held" ]; then
      status=behind
      note="$note · $there"
    else
      status=$state
      reason=$(fact reason)
      note="$note${reason:+ · $reason}"
    fi
  else
    status="to sign"
    fault=$(printf '%s\n' "$proof" | tail -n 1 | sed 's/^.* does not pass\. //; s/^.* holds no proof, .*/not signed yet/; s/ after the spot was signed\.$//; s/, so this is not the spot that was signed\.$//')
    main=$(spot_key main "$spot/spot.toml")
    if [ -n "$(spot_key build "$spot/spot.toml")" ] && [ "$fault" = "$main is missing" ]; then
      status="not built"
      fault="$fault here"
    fi
    note="$fault · $there"
  fi
  printf '%-16s %-10s %s\n' "$name" "$status" "$note"
done
