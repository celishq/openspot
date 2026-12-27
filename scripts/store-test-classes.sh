#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
flag=$1
shift
print() {
  find "$@" -name '*Tests.swift' | sort | sed "s|.*/\(.*\)\.swift|-$flag-testing:OpenspotTests/\1|"
}
[ "$flag" = only ] || { print app/Tests/Store; exit; }
print app/Tests/Store -maxdepth 1
for id; do
  [ -d "store/$id.spot" ] || { echo "The store has no spot $id." >&2; exit 1; }
  [ ! -d "app/Tests/Store/$id" ] || print "app/Tests/Store/$id"
done
