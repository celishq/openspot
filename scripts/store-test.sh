#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/store-ids.sh
ids=$(store_ids store "$@") || { echo "$ids" >&2; exit 1; }
sh scripts/spot-tests.sh . $(printf 'store/%s.spot ' $ids)
make test T="$(sh scripts/store-test-classes.sh $ids | tr '\n' ' ')"
