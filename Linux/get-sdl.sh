#!/bin/sh
# Downloads SDL's official source release and builds it into one static library for the Linux window. SDL is zlib licensed
# (see NOTICE). SDL loads Wayland, X11, EGL and D-Bus itself when the app runs, so none of them are linked.
# usage: get-sdl.sh [folder]      default ~/dl/sdl. The package builds the window when SDL_DIR says where it is (<folder>/current).
set -eu
version=3.4.22
tar=SDL3-$version.tar.gz
sha=60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427
to=${1:-$HOME/dl/sdl}
for tool in cmake ninja cc; do command -v $tool >/dev/null || { echo "$tool is missing: compose-linux check says how to get it." >&2; exit 1; }; done
mkdir -p "$to"
[ -f "$to/$tar" ] || curl -fL --retry 3 -o "$to/$tar" "https://github.com/libsdl-org/SDL/releases/download/release-$version/$tar"
echo "$sha  $to/$tar" | sha256sum -c -
rm -rf "$to/build" "$to/$version"
mkdir "$to/build"
tar -xzf "$to/$tar" -C "$to/build"
# The tests are a shared library, so SDL must be able to go into one. Sound, cameras and controllers are left out. Without Wayland or X11 headers SDL would quietly build without them.
cmake -S "$to/build/SDL3-$version" -B "$to/build/out" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$to/$version" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
  -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_AUDIO=OFF -DSDL_CAMERA=OFF -DSDL_JOYSTICK=OFF -DSDL_HAPTIC=OFF -DSDL_SENSOR=OFF \
  -DSDL_WAYLAND=ON -DSDL_X11=ON -DSDL_KMSDRM=OFF >"$to/build/cmake.log"
grep -E "SDL_(VIDEO_DRIVER_WAYLAND|VIDEO_DRIVER_X11|VIDEO_OPENGL_ES2|VIDEO_OPENGL_EGL|USE_IME|DBUS)|Enabled|Wayland|X11" "$to/build/cmake.log" | head -20 || true
ninja -C "$to/build/out" -j "${JOBS:-3}" install >"$to/build/ninja.log"
rm -rf "$to/build"
ln -sfn "$version" "$to/current"
echo "SDL is in $to/current"
