#!/bin/sh
# Create an isolated, disposable exporter checkout from one committed revision.
set -eu
cd "$(git rev-parse --show-toplevel)"
rev=$(git rev-parse HEAD)
git cat-file -e "$rev:legacy/web/index.html"
dest=$(mktemp -d "${TMPDIR:-/tmp}/jerusalem-cat-export.XXXXXXXX")
git archive --format=tar -o "$dest/source.tar" "$rev"
tar -xf "$dest/source.tar" -C "$dest"
rm "$dest/source.tar"
cp -R "$dest/legacy/web/." "$dest/"
test -f "$dest/index.html"
test -f "$dest/three.js"
test -f "$dest/ios/tools/export.js"
printf '%s\n' "$dest"
