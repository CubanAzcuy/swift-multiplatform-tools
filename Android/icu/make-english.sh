#!/bin/bash
# Makes icudt<version>l-en.dat.gz here, the English-only ICU data that compose-android uses without needing icupkg,
# from the full data in the Swift SDK for Android. Run it when the SDK brings a new ICU version, or remove.awk changes.
# Needs the Android NDK and icupkg (brew install icu4c; apt install icu-devtools). Licence of the data: LICENSE here.
#   usage: make-english.sh [path/to/lib_FoundationICU.a]
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
sdk=${ANDROID_HOME:-$([ -d ~/Library/Android/sdk ] && echo ~/Library/Android/sdk || echo ~/Android/Sdk)}
ndk=${ANDROID_NDK_HOME:-$(ls -d "$sdk"/ndk/*/ | sort -V | tail -1)}
tools=$(ls -d "${ndk%/}"/toolchains/llvm/prebuilt/*/ | head -1)
archive=${1:-$(find -L ~/Library/org.swift.swiftpm/swift-sdks ~/.swiftpm/swift-sdks -path "*swift_static-aarch64/*" -name lib_FoundationICU.a 2>/dev/null | sort -V | tail -1 || true)}
[ -f "$archive" ] || { echo "lib_FoundationICU.a was not found; give its path." >&2; exit 1; }
icupkg=$(command -v icupkg 2>/dev/null || ls /opt/homebrew/opt/icu4c*/sbin/icupkg /usr/local/opt/icu4c*/sbin/icupkg /usr/sbin/icupkg 2>/dev/null | head -1 || true)
[ -n "$icupkg" ] || { echo "icupkg was not found (brew install icu4c; apt install icu-devtools)." >&2; exit 1; }
symbol=$("$tools/bin/llvm-nm" --defined-only "$archive" 2>/dev/null | awk '$3 ~ /^icudt[0-9]+_dat$/ {name = $3} END {print name}')
name=${symbol%_dat}l
work=$(mktemp -d)
(cd "$work" && "$tools/bin/llvm-ar" x "$archive" icu_packaged_data.cpp.o &&
  "$tools/bin/llvm-objcopy" --dump-section ".rodata.$symbol=full.dat" icu_packaged_data.cpp.o /dev/null &&
  mv full.dat "$name.dat" &&
  "$icupkg" -l "$name.dat" | awk -v keep=" en " -f "$here/remove.awk" >remove.txt &&
  mkdir out && "$icupkg" --ignore-deps -r remove.txt "$name.dat" "out/$name.dat" >icupkg.log 2>&1) || { echo "It did not work; see $work" >&2; exit 1; }
gzip -9 -n -c "$work/out/$name.dat" >"$here/$name-en.dat.gz"
rm "$work/out/$name.dat" "$work/$name.dat" "$work/icu_packaged_data.cpp.o" "$work/remove.txt" "$work/icupkg.log"; rmdir "$work/out" "$work"
ls -l "$here/$name-en.dat.gz"
