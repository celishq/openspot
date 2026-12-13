#!/bin/sh
set -e
. "$(dirname "$0")/spot-toml.sh"
. "$(dirname "$0")/checks.sh"
for spot_folder in $spot_folders; do
  for toml in "$spot_folder"/*.spot/spot.toml; do
    command=$(spot_key test "$toml")
    [ -n "$command" ] || continue
    spot=$(dirname "$toml")
    (cd "$spot" && perl -e 'alarm 300; exec @ARGV' /bin/sh -c "$command") >/dev/null 2>&1 || {
      echo "The tests of $spot failed:"
      (cd "$spot" && perl -e 'alarm 300; exec @ARGV' /bin/sh -c "$command")
      exit 1
    }
  done
done
echo "Spot tests passed."
