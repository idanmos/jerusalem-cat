#!/bin/sh
# What a phone really did: fetches the lines that the game keeps in its own cache at every pause (Services/Pace.swift), over the cable and without opening the game.
#     sh ios/tools/pace.sh <device, as xcrun devicectl list devices names it> <bundle id>
# The lines are for this Mac only: never into the repository.
set -e
out=$(mktemp -d)
xcrun devicectl device copy from --device "$1" --domain-type appDataContainer --domain-identifier "$2" --source Library/Caches/pace.txt --destination "$out/pace.txt" > /dev/null
cat "$out/pace.txt"
