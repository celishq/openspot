#!/bin/sh
set -eu
cd "$(dirname "$0")/../app/Tests/Spots/store"
classes() {
  find "$@" -name '*Tests.swift' | sed 's|.*/||; s|\.swift$||' | sort
}
[ $# -gt 0 ] || { classes .; exit; }
classes . -maxdepth 1
for id; do
  [ ! -d "$id" ] || classes "$id"
done
