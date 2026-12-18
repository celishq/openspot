#!/bin/sh
. "$TASKS/checks.sh"
lint || exit 1
[ "$(ls -d "$PLACE"/spots/*.spot | wc -l | tr -d ' ')" = 1 ] || { echo "not one spot folder"; exit 1; }
