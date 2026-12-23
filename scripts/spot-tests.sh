#!/bin/sh
set -e
. "$(dirname "$0")/spot-toml.sh"
. "$(dirname "$0")/checks.sh"
stand_in=$(mktemp -d)
trap 'rm -rf "$stand_in"' EXIT
printf '#!/bin/sh\necho "$*" >>"%s/calls"\necho "A test of a spot called openspot $*. Give the spot a stand-in for it." >&2\nexit 1\n' "$stand_in" >"$stand_in/openspot"
chmod +x "$stand_in/openspot"
PATH=$stand_in:$PATH
export PATH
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
    [ ! -e "$stand_in/calls" ] || {
      echo "The tests of $spot called openspot, and a stand-in took each call:"
      cat "$stand_in/calls"
      exit 1
    }
  done
done
echo "Spot tests passed."
