#!/bin/sh
# The flags of `swift build` that Skia and SDL need, one on a line: their folders, and -fno-rtti as Skia itself is built.
# They are not in swift-multiplatform's Package.swift because SwiftPM takes no version of a package with unsafe flags.
# usage: export COMPOSE_SKIA_FLAGS=given; swift build $(skia-flags.sh)      SKIA_DIR and SDL_DIR say where the two are
set -eu
case "$(uname -m)" in aarch64|arm64) libraries=out/Release-linux-arm64 ;; *) libraries=out/Release-linux-x64 ;; esac
[ -n "${SKIA_DIR:-}" ] && [ -f "$SKIA_DIR/$libraries/libskia.a" ] || exit 0
printf '%s\n' -Xcxx "-I$SKIA_DIR" -Xcxx -fno-rtti -Xlinker "-L$SKIA_DIR/$libraries"
[ ! -f "${SDL_DIR:-/none}/lib/libSDL3.a" ] || printf '%s\n' -Xcxx "-I$SDL_DIR/include" -Xlinker "-L$SDL_DIR/lib"
