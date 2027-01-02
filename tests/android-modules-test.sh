#!/bin/bash
# android-modules-test.sh: packages with Kotlin, for Android/modules.sh and the app template. Needs no SDK, no Swift and no network:
# the list of the app's packages is written by hand, as compose-common.sh keeps it.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); TOOLS_REPO=$HERE/..
T=$(mktemp -d "${TMPDIR:-$HOME}/android-modules.XXXXXX"); trap 'rm -rf "$T"' EXIT
T=$(cd "$T" && pwd)
failed=0
expect() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$2', got '$3'"; failed=1; fi; }
# package <folder> [folders with a build.gradle.kts, in it]
package() {
  local p=$T/$1 m; shift; mkdir -p "$p"; : >"$p/Package.swift"
  for m in "$@"; do mkdir -p "$p/$m"; : >"$p/$m/build.gradle.kts"; done
}
# app <folder> <packages>: the app and the list of what it is made of.
app() {
  local a=$T/$1 p; shift; mkdir -p "$a/.build"; : >"$a/Package.swift"
  { echo "# GitHub "; for p in "$@"; do echo "$T/$p"; done; } >"$a/.build/packages-android.txt"   # the key compose-common.sh writes: source, then the Foundation choice (none here)
}
modules() { ( unset SWIFT_MULTIPLATFORM_LOCAL; HERE=$TOOLS_REPO/Android; . "$HERE/../compose-common.sh"; . "$HERE/modules.sh"
  COMPOSE_PLATFORM=android; PACKAGE=$T/$1; gradle_modules ); }

package lib Android Android/camera Android/location
mkdir -p "$T/lib/Android/src/main"
package "with space/parts" Android/ble
package plain
package old android
app one lib "with space/parts" plain old
modules one
out=$T/one/.build/android-modules
expect "the list, one module a line" "$(printf '%s\t%s\n' lib "$T/lib/Android" lib-camera "$T/lib/Android/camera" lib-location "$T/lib/Android/location" parts-ble "$T/with space/parts/Android/ble")" "$(cat "$out.txt")"
expect "settings includes each once" 4 "$(grep -c '^if (findProject(":[^"]*") == null) include(":[^"]*")$' "$out.gradle.kts")"
expect "settings has a module's folder" 1 "$(grep -cxF "project(\":parts-ble\").projectDir = file(\"$T/with space/parts/Android/ble\")" "$out.gradle.kts")"
expect "the app depends on each" 4 "$(grep -c '^    "implementation"(project(":[^"]*"))$' "$out-app.gradle.kts")"

app none plain
modules none
expect "no Kotlin: an empty list" "" "$(cat "$T/none/.build/android-modules.txt")"
expect "no Kotlin: nothing included" 0 "$(grep -c include "$T/none/.build/android-modules.gradle.kts" || true)"

package 'do$lar' Android
app money 'do$lar'
modules money
expect "a dollar is no Kotlin template" 1 "$(grep -cF 'include(":do\$lar")' "$T/money/.build/android-modules.gradle.kts")"

package lib-camera Android
app twice lib lib-camera
expect "two modules of one name stop the build" 1 "$(modules twice >/dev/null 2>&1 && echo 0 || echo 1)"
package app Android
app itself app
expect "no module may be called app" 1 "$(modules itself >/dev/null 2>&1 && echo 0 || echo 1)"

# new-module, run as it is typed, from a folder inside the package.
new() { (cd "$T/$1" && shift && "$TOOLS_REPO/Android/compose-android" new-module "$@" >/dev/null 2>&1) && echo 0 || echo 1; }
package fresh-kit
mkdir -p "$T/fresh-kit/Sources"
expect "new-module" 0 "$(new fresh-kit/Sources camera)"
M=$T/fresh-kit/Android/camera
expect "it has a build file" 1 "$(grep -cF 'namespace = "com.example.freshkit.camera"' "$M/build.gradle.kts")"
expect "a manifest" 1 "$(grep -c '^<manifest ' "$M/src/main/AndroidManifest.xml")"
expect "and keeps its names from R8" 1 "$(grep -cxF -- '-keep class com.example.freshkit.camera.** { *; }' "$M/consumer-rules.pro")"
expect "the package's name is Gradle's to fill in" 1 "$(grep -cF '":${projectDir.parentFile.parentFile.name}"' "$M/build.gradle.kts")"
expect "not twice" 1 "$(new fresh-kit camera)"
app user fresh-kit; modules user
expect "a build takes it" "$(printf '%s\t%s' fresh-kit-camera "$M")" "$(cat "$T/user/.build/android-modules.txt")"
printf 'android {\n    namespace = "org.kit.core"\n}\n' >"$T/lib/Android/build.gradle.kts"
expect "beside a module" 0 "$(new lib le-scan)"
expect "its namespace goes under that one's" 1 "$(grep -cF 'namespace = "org.kit.core.lescan"' "$T/lib/Android/le-scan/build.gradle.kts")"
expect "--id" 0 "$(new lib radio --id org.other.radio)"
expect "--id is the namespace" 1 "$(grep -cF 'namespace = "org.other.radio"' "$T/lib/Android/radio/build.gradle.kts")"
expect "a name with a slash" 1 "$(new lib a/b)"
expect "a name that is Gradle's" 1 "$(new lib src)"
expect "an app's own android folder" 1 "$(new old camera)"
mkdir -p "$T/nowhere"
expect "no package" 1 "$(new nowhere camera)"

# What a new app applies is what is written.
P=$TOOLS_REPO/template/platform/android
expect "template: settings applies the modules" 1 "$(grep -cF 'file("../../.build/android-modules.gradle.kts")' "$P/settings.gradle.kts")"
expect "template: the app depends on them" 1 "$(grep -cF 'rootProject.file("../../.build/android-modules-app.gradle.kts")' "$P/app/build.gradle.kts")"
expect "template: no lines of its own" 0 "$(cat "$P/settings.gradle.kts" "$P/app/build.gradle.kts" | grep -cE 'android-modules\.txt|childProjects' || true)"

# A name with a space: every value of the Xcode project that holds it has to be in quotes.
"$TOOLS_REPO/swift-multiplatform" new "$T/spaced" --name 'My "Best" App' >/dev/null
expect "template: the Xcode project quotes the name" 2 "$(grep -cF 'INFOPLIST_KEY_CFBundleDisplayName = "My \"Best\" App";' "$T/spaced/platform/ios/spaced.xcodeproj/project.pbxproj")"

[ $failed = 0 ] && echo "All passed." || { echo "Some failed."; exit 1; }
