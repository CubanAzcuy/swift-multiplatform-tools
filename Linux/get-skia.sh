#!/bin/sh
# Downloads the Skia that the Linux player links with: JetBrains' skia-pack build (what Skiko uses), static, for arm64.
# Skia is BSD-3 (see NOTICE). Nothing in the archive is run.
# usage: get-skia.sh [folder]      default ~/dl/skia. The package builds the player when SKIA_DIR says where it is (<folder>/current).
set -eu
tag=m144-e2e6623374-4
zip=Skia-$tag-linux-Release-arm64.zip
sha=2c66dc45e6ede6fa87682d617a390059894592d3d0cd2d7f72afded830fb3a9e
[ "$(uname -m)" = aarch64 ] || { echo "Only arm64 has its checksum here." >&2; exit 1; }
to=${1:-$HOME/dl/skia}
mkdir -p "$to"
[ -f "$to/$zip" ] || curl -fL --retry 3 -o "$to/$zip" "https://github.com/JetBrains/skia-pack/releases/download/$tag/$zip"
echo "$sha  $to/$zip" | sha256sum -c -
rm -rf "$to/$tag"
mkdir "$to/$tag"
unzip -q "$to/$zip" -d "$to/$tag"
ln -sfn "$tag" "$to/current"
echo "Skia is in $to/current"
