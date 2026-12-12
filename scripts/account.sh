#!/bin/sh
set -e
cd "$(dirname "$0")/.."
state=.temp/openspot
file=$state/account
case "$1" in
  "")
    if [ -f "$file" ]; then
      handle=$(sed -n 's/^handle //p' "$file")
      echo "${handle:-An account with no handle} is signed in to the Debug build."
    else
      echo "No one is signed in to the Debug build. Run make account AS=alice, AS=bob or AS=carol."
    fi
    exit 0
    ;;
  none)
    rm -f "$file"
    echo "No one is signed in to the Debug build."
    exit 0
    ;;
  alice)
    words="abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"
    id=5e297f06b331235ea62f9854d099835e0725e09a0e12fae0c9135b7ea62ccd51
    symbol=leaf
    finish=foil
    ;;
  bob)
    words="legal winner thank year wave sausage worth useful legal winner thank yellow"
    id=86bc370d994f72cf11b657d9fb9d815aecdae747696c8bf57b5fab20ba606a91
    symbol=flame
    finish=sheen
    ;;
  carol)
    words="letter advice cage absurd amount doctor acoustic avoid letter advice cage above"
    id=59bd444baf8e32bbf11e2fbb4bc7dfee7870279ab8d63e017ab1372fed3e2920
    symbol=star
    finish=none
    ;;
  *)
    echo "make account takes AS=alice, AS=bob, AS=carol or AS=none." >&2
    exit 1
    ;;
esac
mkdir -p "$state"
rm -f "$file"
(umask 077 && printf 'nip06 %s\nbacked-up\nhandle %s\n' "$words" "$1" > "$file")
mkdir -p "$state/accounts/$id/chop"
printf 'symbol = "%s"\nfinish = "%s"\n' "$symbol" "$finish" > "$state/accounts/$id/chop/chop.toml"
echo "$1 is signed in to the Debug build, as account $id."
