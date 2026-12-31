#!/bin/bash
# foundation-scan-test.sh: small packages with and without Foundation imports, for foundation-scan.py and compose-common.sh.
# Runs on Linux (and on a Mac with ANDROID=1, using the Swift SDK for Android). Also checks that SwiftPM reads a
# manifest again when COMPOSE_FOUNDATION changes, in a package fetched by URL too. Needs git, no network.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SCAN=$HERE/../foundation-scan.py
T=$(mktemp -d "${TMPDIR:-$HOME}/foundation-scan.XXXXXX"); trap 'rm -rf "$T"' EXIT
SWIFTC=${SWIFTC:-$(command -v swiftc)}; SWIFT=${SWIFT:-swift}
if [ "${ANDROID:-}" = 1 ]; then
  SDK=$(ls -d ~/.swiftpm/swift-sdks/*android*/swift-android | head -1)
  NDK=$(ls -d "${ANDROID_HOME:-$HOME/Library/Android/sdk}"/ndk/*/toolchains/llvm/prebuilt/*/sysroot | tail -1)
  TARGET=(--platform android --triple aarch64-unknown-linux-android29 --sdk "$NDK" --resource-dir "$SDK/swift-resources/usr/lib/swift-aarch64")
else TARGET=(--platform linux --triple "$(uname -m)-unknown-linux-gnu"); fi
failed=0
expect() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$2', got '$3'"; failed=1; fi; }
scan() { python3 -I "$SCAN" --package "$T/$1" --product App --swiftc "$SWIFTC" --swift "$SWIFT" "${TARGET[@]}" ${2:+--cache "$2"}; }
# package <folder> <name> <manifest's targets> [dependencies]
package() {
  mkdir -p "$T/$1"
  cat >"$T/$1/Package.swift" <<T
// swift-tools-version:6.0
import PackageDescription
let package = Package(name: "$2", products: [.library(name: "$2", targets: ["$2"])], dependencies: [${4:-}], targets: [$3])
T
}
source_() { mkdir -p "$T/$1/Sources/$2"; printf '%b\n' "$3" >"$T/$1/Sources/$2/$2.swift"; }

# Third-party-like packages.
package plain Plain '.target(name: "Plain")';          source_ plain Plain 'import Foundation\npublic let a = 1'
package uikit Uikit '.target(name: "Uikit")';          source_ uikit Uikit '#if canImport(UIKit)\nimport Foundation\nimport UIKit\n#endif\npublic let a = 1'
package essentials Ess '.target(name: "Ess")';         source_ essentials Ess '#if canImport(FoundationEssentials)\nimport FoundationEssentials\n#endif\npublic let a = 1'
package net Net '.target(name: "Net")';                source_ net Net '#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif\npublic let a = 1'
package ours Ours '.target(name: "Ours")';             source_ ours Ours 'import Foundation\npublic let a = 1'; echo yes >"$T/ours/compose-foundation-fallback"
app() {   # app <folder> <dependency folder> <product> [condition]
  package "$1" App '.target(name: "App", dependencies: [.product(name: "'"$3"'", package: "'"$2"'"'"${4:+, condition: $4}"')]), .testTarget(name: "AppTests", dependencies: ["App"])' ".package(path: \"../$2\")"
  source_ "$1" App 'public let b = 2'
  mkdir -p "$T/$1/Tests/AppTests"; echo 'import Foundation' >"$T/$1/Tests/AppTests/T.swift"
}
app a-plain plain Plain;       expect "a plain import counts" "1 Plain (plain) imports Foundation" "$(scan a-plain)"
app a-uikit uikit Uikit;       expect "inside canImport(UIKit) it does not; tests do not" 0 "$(scan a-uikit)"
app a-ess essentials Ess;      expect "FoundationEssentials does not" 0 "$(scan a-ess)"
app a-net net Net;             expect "FoundationNetworking does" "1 Net (net) imports FoundationNetworking" "$(scan a-net)"
app a-ours ours Ours;          expect "a library with its own replacement does not" 0 "$(scan a-ours)"
app a-ios plain Plain '.when(platforms: [.iOS])';   expect "a dependency for iOS only does not" 0 "$(scan a-ios)"
package a-own App '.target(name: "App", swiftSettings: [.define("WANTS")])'; source_ a-own App '#if WANTS\nimport Foundation\n#endif'
expect "the app's own import counts, with its defines" "1 App (a-own) imports Foundation" "$(scan a-own)"

# A package's traits are compile conditions, and someone else in the graph can turn one on.
package a-trait App '.target(name: "App")'; source_ a-trait App '#if Full\nimport Foundation\n#endif'
sed -i.bak 's|dependencies: \[\], targets:|traits: ["Full", .default(enabledTraits: ["Full"])], dependencies: [], targets:|; s|swift-tools-version:6.0|swift-tools-version:6.1|' "$T/a-trait/Package.swift"; rm "$T/a-trait/Package.swift.bak"
expect "a default trait counts" "1 App (a-trait) imports Foundation" "$(scan a-trait)"

# The answer is kept until something changes.
C=$T/cache.json
expect "cache: first" 0 "$(scan a-uikit "$C")"
start=$(date +%s%N); expect "cache: again" 0 "$(scan a-uikit "$C")"; echo "     from the cache in $(( ($(date +%s%N) - start) / 1000000 )) ms"
sleep 1; source_ uikit Uikit 'import Foundation\npublic let a = 1'
expect "cache: a source changed" "1 Uikit (uikit) imports Foundation" "$(scan a-uikit "$C")"
sleep 1; source_ uikit Uikit 'public let a = 1'; expect "cache: and back" 0 "$(scan a-uikit "$C")"
sleep 1; echo 'import Foundation' >"$T/uikit/Sources/Uikit/more.swift"
expect "cache: a file added" "1 Uikit (uikit) imports Foundation" "$(scan a-uikit "$C")"

# compose-common.sh: chooses and exports COMPOSE_FOUNDATION; one set by hand or in compose.properties wins.
choose() { ( HERE=$HERE; . "$HERE/../compose-common.sh"; ROOT=$T/$1; PACKAGE=$ROOT; touch "$ROOT/compose.properties"
  choose_foundation linux "$(uname -m)-unknown-linux-gnu" App >/dev/null; echo "$COMPOSE_FOUNDATION" ); }
if [ "${ANDROID:-}" != 1 ]; then
  expect "chosen: an import" 1 "$(unset COMPOSE_FOUNDATION; choose a-plain)"
  expect "chosen: none" 0 "$(unset COMPOSE_FOUNDATION; choose a-ess)"
  expect "set by hand" 0 "$(COMPOSE_FOUNDATION=0 choose a-plain)"
  echo 'COMPOSE_FOUNDATION=1' >"$T/a-ess/compose.properties"
  expect "set in compose.properties" 1 "$(unset COMPOSE_FOUNDATION; choose a-ess)"
fi

# SwiftPM reads manifests again when COMPOSE_FOUNDATION changes, in a package fetched by URL too.
package remote Remote '.target(name: "Remote")'
sed -i.bak 's|^import PackageDescription|import PackageDescription\nlet variant = Context.environment["COMPOSE_FOUNDATION"] ?? "unset"|; s|targets: \[.target(name: "Remote")\])|targets: [.target(name: "Remote", swiftSettings: [.define("F" + variant)])])|' "$T/remote/Package.swift"; rm "$T/remote/Package.swift.bak"
source_ remote Remote '#if F1\nimport Foundation\n#endif\npublic let a = 1'
(cd "$T/remote" && git init -q && git add -A && git -c user.name=t -c user.email=t@example.com commit -qm r && git tag 1.0.0)
package a-url App '.target(name: "App", dependencies: [.product(name: "Remote", package: "remote")])' ".package(url: \"file://$T/remote\", from: \"1.0.0\")"
source_ a-url App 'public let b = 2'
(cd "$T/a-url" && $SWIFT package resolve >/dev/null 2>&1)
define() { (cd "$T/a-url" && COMPOSE_FOUNDATION=$1 $SWIFT package --package-path .build/checkouts/remote dump-package | grep -oE '"F[a-z0-9]+"' | head -1); }
graph() { (cd "$T/a-url" && COMPOSE_FOUNDATION=$1 $SWIFT package dump-package >/dev/null && COMPOSE_FOUNDATION=$1 $SWIFT build -v 2>&1 | grep -oE -- "-DF[a-z0-9]+" | head -1); }
for v in 1 0 1; do expect "manifest of a URL package, COMPOSE_FOUNDATION=$v (dump)" "\"F$v\"" "$(define $v)"; done
for v in 1 0 1; do rm -rf "$T/a-url/.build/debug" "$T/a-url/.build/out"; expect "the same in a build's compile line, =$v" "-DF$v" "$(graph $v)"; done
[ $failed = 0 ] && echo "All passed." || { echo "Some failed."; exit 1; }
