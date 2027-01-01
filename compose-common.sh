# What compose-android and compose-linux share. Sourced by both, after they set HERE (their own folder).
PLATFORMS=$(cd "$HERE/.." && pwd)
SWIFT_VERSION=${SWIFT_VERSION:-6.4.4}
SWIFT_SDK=${SWIFT_SDK:-swift-$SWIFT_VERSION-RELEASE_android}
# Where the Mac and Linux keep caches, without the tool's name.
CACHES=$([ -d ~/Library/Caches ] && echo ~/Library/Caches || echo "${XDG_CACHE_HOME:-$HOME/.cache}")
SWIFTLY=$(command -v swiftly || true)
for d in ~/.swiftly/bin/swiftly ~/.local/share/swiftly/bin/swiftly; do [ -n "$SWIFTLY" ] || { [ -x "$d" ] && SWIFTLY=$d; } || true; done
say() { printf '\033[1m%s\033[0m\n' "$*"; }
die() { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
# One line of `check`: row ok "what"  or  row no "what" "how to get it". Sets bad=1.
row() { if [ "$1" = ok ]; then printf '  \033[32m✓\033[0m %s\n' "$2"; else printf '  \033[31m✗\033[0m %s\n      %s\n' "$2" "$3"; bad=1; fi; }
# From the package's folder: swiftly fails in a folder that holds one called "swift".
swift_() { (cd "${PACKAGE:-$HERE}" && if [ -n "$SWIFTLY" ]; then "$SWIFTLY" run swift "$@" "+$SWIFT_VERSION"; else swift "$@"; fi); }
# Where the toolchain keeps lldb, lldb-dap and swift-demangle.
tool() {
  if [ -n "$SWIFTLY" ]; then (cd "${PACKAGE:-$HERE}" && "$SWIFTLY" run which "$1" "+$SWIFT_VERSION") 2>/dev/null || die "$1 is not in Swift $SWIFT_VERSION."
  else command -v "$1" || die "$1 was not found."; fi
}
# Foundation or our small replacement, on Android, Linux and the web: COMPOSE_FOUNDATION=1 when anything in the app imports Foundation
# there, else 0, and our manifests read it. Nobody has to set it, foundation-scan.py asks the compiler; set by hand, or in
# compose.properties, it forces one. Call it before the packages are asked for. $1: android, linux or web, $2: the triple,
# $3: the app's product; what follows goes to the scan (--sdk, --resource-dir).
choose_foundation() {
  [ -z "${FOUNDATION_CHOSEN:-}" ] || return 0
  local forced=${COMPOSE_FOUNDATION:-} answer swiftc start=$SECONDS platform=$1 triple=$2 product=$3; shift 3
  FOUNDATION_CHOSEN=1
  [ -n "$forced" ] || forced=$(property COMPOSE_FOUNDATION)
  if [ -n "$forced" ]; then export COMPOSE_FOUNDATION=$forced; say "Foundation: COMPOSE_FOUNDATION=$forced, as told"; return; fi
  command -v python3 >/dev/null || { export COMPOSE_FOUNDATION=1; say "Foundation: yes (python3, which looks for who needs it, was not found)"; return; }
  swiftc=$(tool swiftc)
  answer=$(python3 -I "$PLATFORMS/foundation-scan.py" --package "$PACKAGE" --product "$product" --platform "$platform" --triple "$triple" \
    --swiftc "$swiftc" ${SWIFTLY:+--swiftly "$SWIFTLY" --toolchain "$SWIFT_VERSION"} --cache "$PACKAGE/.build/foundation-$platform.json" "$@") ||
    die "Could not find out whether the app needs Foundation. Set COMPOSE_FOUNDATION=1 or 0 in compose.properties."
  export COMPOSE_FOUNDATION=${answer%% *}
  if [ "$COMPOSE_FOUNDATION" = 1 ]; then say "Foundation: yes, ${answer#1 } ($((SECONDS - start)) s)"
  else say "Foundation: no, nothing in the app asks for it ($((SECONDS - start)) s)"; fi
}
# The errors of a Swift build's log, without colours, so an editor can jump to them.
swift_errors() { sed $'s/\x1b\\[[0-9;]*m//g' "$1" | grep -E '^/.*: error:|^error:' | sort -u | head -40 || true; }
property() { sed -n "s/^$1=//p" "$ROOT/compose.properties" | head -1; }
# The app's folder: this one or one above it with compose.properties.
app_root() {
  ROOT=$PWD
  while [ ! -f "$ROOT/compose.properties" ]; do [ "$ROOT" = / ] && return 1; ROOT=$(dirname "$ROOT"); done
}
# An app with screen fallbacks lists the replaced files in its Package.swift; its own tool brings that list up to date before a build.
# Nothing happens in an app without the tool, or with SMP_NO_FALLBACK_REFRESH=1. Quiet unless it fails. $ROOT: the app.
refresh_fallback() {
  local tool=$ROOT/tools/swift/screen-fallback/refresh package=$ROOT said
  [ -x "$tool" ] && [ "${SMP_NO_FALLBACK_REFRESH:-}" != 1 ] || return 0
  [ ! -f "$ROOT/compose.properties" ] || package=$ROOT/$(property package)
  # The tool calls plain swift, which a shell from ssh may not have on its PATH.
  said=$(cd "$package" && { command -v swift >/dev/null || [ -z "$SWIFTLY" ] || PATH=$PATH:$(dirname "$SWIFTLY"); } && "$tool" "$package" 2>&1) ||
    { printf '%s\n' "$said" >&2; die "$tool failed. SMP_NO_FALLBACK_REFRESH=1 builds without it."; }
}
# Whether the app's manifest, or that of a package in the list $1, is newer than the list or gone.
newer_manifest() {
  local p; [ ! "$PACKAGE/Package.swift" -nt "$1" ] || return 0
  while IFS= read -r p; do [ -f "$p/Package.swift" ] && [ ! "$p/Package.swift" -nt "$1" ] || return 0; done < <(sed 1d "$1")
  return 1
}
# The folders of the packages the app is made of, one a line, as Swift Package Manager has them: checkouts from GitHub, or folders on this
# computer when SWIFT_MULTIPLATFORM_LOCAL is set. Asked again when a manifest, the platform, that variable or COMPOSE_FOUNDATION changed.
packages() {
  local list=$PACKAGE/.build/packages-$COMPOSE_PLATFORM.txt key="# ${SWIFT_MULTIPLATFORM_LOCAL:-GitHub} ${COMPOSE_FOUNDATION:-}" json
  if [ ! -s "$list" ] || [ "$(head -1 "$list")" != "$key" ] || [ "$PACKAGE/Package.resolved" -nt "$list" ] || newer_manifest "$list"; then
    mkdir -p "$PACKAGE/.build"
    json=$(swift_ package show-dependencies --format json 2>"$list.log") || { grep -E 'error|fatal' "$list.log" | head -5 >&2; die "Swift Package Manager could not get the app's packages. Everything it said: $list.log
If it could not log in to GitHub: gh auth login, then gh auth setup-git"; }
    { echo "$key"; printf '%s\n' "$json" | sed -n 's/^ *"path" *: *"\(.*\)",*$/\1/p' | sed 's#\\/#/#g' | awk '!seen[$0]++'; } >"$list.new"; mv "$list.new" "$list"
  fi
  sed 1d "$list"
}
# Swift Multiplatform itself, among them.
library() {
  local all p; all=$(packages) || exit 1
  while IFS= read -r p; do [ ! -d "$p/Sources/SwiftMultiplatformMacros" ] || { LIBRARY=$p; return; }; done <<<"$all"
  die "This app does not use Swift Multiplatform: it is not among the dependencies in Package.swift."
}
mb() { awk -v b="$1" 'BEGIN{printf "%.1f MB", b/1048576}'; }
# The modules that take the most room. $1: the output of `nm -S --radix=d --defined-only`.
biggest() {
  local bytes module
  # A Swift name starts with its module's name. bss takes no room in the file.
  awk 'NF==4 && $3!~/[bB]/ { n=$4; m="C and C++"
      if (n ~ /^(_ZN[0-9]*icu_|icudt)/) m="ICU"
      else if (n ~ /^\$s[0-9]/) { l=substr(n,3)+0; m=substr(n,3+length(l ""),l) }
      else if (n ~ /^\$s[sS]/ && n !~ /^\$sSo/) m="Swift standard library"
      size[m]+=$2 } END { for (m in size) printf "%d %s\n", size[m], m }' "$1" | sort -rn | head -6 |
    while read -r bytes module; do printf '    %8s  %s\n' "$(mb "$bytes")" "$module"; done
}
# Text that goes into the replacement of a sed "s|…|…|".
esc() { printf '%s' "$1" | sed -e 's/[&|\\]/\\&/g'; }
# The editor's settings of a new app, for $1 (android or linux), with this computer's paths, into the folder $2.
editor_defaults() {
  if [ "$1" = android ]; then
    local f
    for f in .vscode/settings.json .sourcekit-lsp/config.json; do
      sed -e "s|__MACROS__|$(esc "$CACHES/compose-android/SwiftMultiplatformMacros")|g" -e "s|__SDK__|$SWIFT_SDK|g" "$PLATFORMS/template/$f" >"$2/$(basename "$f")"
    done
    return
  fi
  # On Linux the editor builds for the computer itself, and compiles the @Composable plugin as any package's macro.
  local env='"COMPOSE_PLATFORM": "linux"' skia=${SKIA_DIR:-$HOME/dl/skia/current} sdl=${SDL_DIR:-$HOME/dl/sdl/current}
  ! ls "$skia"/out/*/libskia.a >/dev/null 2>&1 || env="$env, \"SKIA_DIR\": \"$skia\""
  [ ! -f "$sdl/lib/libSDL3.a" ] || env="$env, \"SDL_DIR\": \"$sdl\""
  printf '{\n  "swift.swiftEnvironmentVariables": { %s }\n}\n' "$env" >"$2/settings.json"
  printf '{\n  "swiftPM": { "scratchPath": ".build/editor" }\n}\n' >"$2/config.json"
}
# Writes the editor's settings of the app $1, for $2 (android or linux). A file that is there keeps all it says: only keys
# it does not have are added.
editor_settings() {
  local f ours
  mkdir -p "$1/.vscode" "$1/.sourcekit-lsp"
  ours=$(mktemp -d "${TMPDIR:-/tmp}/compose-editor.XXXXXX"); editor_defaults "$2" "$ours"
  for f in .vscode/settings.json .sourcekit-lsp/config.json; do
    if command -v python3 >/dev/null; then python3 -I "$PLATFORMS/editor-settings.py" "$1/$f" "$ours/$(basename "$f")"
    elif [ ! -f "$1/$f" ]; then cp "$ours/$(basename "$f")" "$1/$f"
    else say "Left as it is, adding to it needs python3: $1/$f"; fi
  done
  rm -rf "$ours"
}
# The VS Code extension as a .vsix at $1 (a whole path). $2: where swift-multiplatform is, for the extension to call; without it,
# the one on the PATH.
pack_extension() {
  local stage=$1.stage
  rm -rf "$stage" "$1"; cp -R "$PLATFORMS/Android/vscode" "$stage"; cp "$PLATFORMS/LICENSE" "$stage/extension/LICENSE.txt"
  [ -z "${2:-}" ] || printf '{ "tool": "%s" }\n' "$2" >"$stage/extension/tool.json"
  if command -v zip >/dev/null; then (cd "$stage" && zip -qr "$1" .)
  elif command -v python3 >/dev/null; then (cd "$stage" && python3 -I -m zipfile -c "$1" '[Content_Types].xml' extension.vsixmanifest extension)
  else die "Packing the extension needs zip or python3."; fi
  rm -rf "$stage"
}
# `editor`, of compose-android and compose-linux: installs the extension, and writes the settings of the app in this folder
# for $1 (android or linux).
editor_install() {
  local code; code=$(command -v code || true)
  local at
  for at in "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" /usr/share/code/bin/code /snap/bin/code; do
    [ -n "$code" ] || [ ! -x "$at" ] || code=$at
  done
  [ -n "$code" ] || die "VS Code was not found."
  mkdir -p "$CACHE"; pack_extension "$CACHE/editor.vsix" "$PLATFORMS/swift-multiplatform"
  # Its name before it was Swift Multiplatform: both together would show every button twice.
  ! "$code" --list-extensions 2>/dev/null | grep -qx metalcompose.compose-android || "$code" --uninstall-extension metalcompose.compose-android >/dev/null 2>&1 || true
  "$code" --install-extension "$CACHE/editor.vsix" --force >/dev/null 2>&1 || die "VS Code did not take the extension: $CACHE/editor.vsix"
  ! app_root || editor_settings "$ROOT" "$1"
  say "Added. In a window that is already open: Cmd-Shift-P > Reload Window."
}
# Makes a new app in $TARGET, named $NAME with the id $ID: modules for all platforms, and the native projects in platform/.
new_app() {
  [ -n "$TARGET" ] || die "Where? $(basename "$0") new MyApp"
  [ ! -e "$TARGET" ] || die "$TARGET exists already."
  local folder; folder=$(basename "$TARGET"); local product; product=$(echo "$folder" | tr -cd 'A-Za-z0-9'); [[ $product =~ ^[A-Za-z] ]] || die "The folder's name has to start with a letter."
  case $product in Core|CoreTests|AppData|FeatureHome|SharedApp|AndroidApp|LinuxApp|App|SwiftMultiplatform) die "$product is taken. Pick another name." ;; esac
  local name=${NAME:-$folder} id=${ID:-com.example.$(echo "$product" | tr 'A-Z' 'a-z')}
  [[ $id =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$ ]] || die "$id is not a valid app id. Use lowercase words with dots, such as com.example.myapp"
  mkdir -p "$TARGET"; cp -R "$PLATFORMS/template/." "$TARGET/"; TARGET=$(cd "$TARGET" && pwd)
  find "$TARGET" -type f ! -name '*.jar' -print0 | while IFS= read -r -d '' f; do
    local shown=$name
    case $f in
      *.xml) shown=$(printf '%s' "$name" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/"/\&quot;/g') ;;
      *.swift|*.pbxproj|*.yml) shown=$(printf '%s' "$name" | sed -e 's/[\"]/\\&/g') ;;
    esac
    sed -e "s|__PRODUCT__|$product|g" -e "s|__NAME__|$(esc "$shown")|g" -e "s|__ID__|$id|g" \
      -e "s|__MACROS__|$(esc "$CACHES/compose-android/SwiftMultiplatformMacros")|g" -e "s|__SDK__|$SWIFT_SDK|g" -e "s|__SWIFT__|$SWIFT_VERSION|g" "$f" >"$f.new"
    [ ! -x "$f" ] || chmod +x "$f.new"; mv "$f.new" "$f"
  done
  mv "$TARGET/platform/ios/__PRODUCT__.xcodeproj" "$TARGET/platform/ios/$product.xcodeproj"
  say "Made $TARGET"; echo "  cd \"$TARGET\""
}
