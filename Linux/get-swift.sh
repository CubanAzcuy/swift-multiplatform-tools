#!/bin/sh
# For CI on ubuntu-26.04: GitHub's images are not all of one age, and the older ones come with an older Swift. Where the
# Swift there is not the one the tools use, this gets swift.org's release and checks its signature.
# usage: get-swift.sh [folder]      default ~/dl/swift. Puts its bin folder in $GITHUB_PATH, if that is set.
set -eu
version=6.4.4
if swift --version 2>/dev/null | grep "version $version" >/dev/null; then echo "Swift $version is here."; exit 0; fi
case "$(uname -m)" in x86_64) platform=ubuntu2604 file=ubuntu26.04 ;; aarch64) platform=ubuntu2604-aarch64 file=ubuntu26.04-aarch64 ;; *) echo "No Swift for $(uname -m)." >&2; exit 1 ;; esac
tar=swift-$version-RELEASE-$file.tar.gz
url=https://download.swift.org/swift-$version-release/$platform/swift-$version-RELEASE/$tar
to=${1:-$HOME/dl/swift}
mkdir -p "$to"
curl -fL --retry 3 -o "$to/$tar" "$url"
curl -fL --retry 3 -o "$to/$tar.sig" "$url.sig"
GNUPGHOME=$(mktemp -d "$to/gpg.XXXXXX"); export GNUPGHOME
# swift.org's keys (www.swift.org/keys/all-keys.asc) are kept beside this script: fetching them failed some runs. A release signed
# with a newer key fails the check below until the file is fetched again.
gpg --quiet --import "$(dirname "$0")/../keys/swift-keys.asc"
gpg --verify "$to/$tar.sig" "$to/$tar"
tar -xzf "$to/$tar" -C "$to"
rm "$to/$tar"
bin=$to/swift-$version-RELEASE-$file/usr/bin
"$bin/swift" --version
[ -z "${GITHUB_PATH:-}" ] || echo "$bin" >>"$GITHUB_PATH"
