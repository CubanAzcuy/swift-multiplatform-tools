#!/bin/bash
# editor-test.sh: the `editor` commands and the editor's settings. Needs python3, no SDK, no Swift, no VS Code and no network:
# a program that only writes down what it is asked stands for `code`.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); TOOLS_REPO=$(cd "$HERE/.." && pwd)
T=$(mktemp -d "${TMPDIR:-$HOME}/editor-test.XXXXXX"); trap 'rm -rf "$T"' EXIT
T=$(cd "$T" && pwd)
failed=0
expect() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$2', got '$3'"; failed=1; fi; }
# has <file> <text>: how many lines hold it.
has() { grep -cF -- "$2" "$1" || true; }
# A settings file's value, comments and trailing commas left out: value <file> <key> [<key>…]
value() {
  python3 -c '
import json, re, sys
text = open(sys.argv[1], encoding="utf-8").read()
text = re.sub(r"(\"(?:\\.|[^\"\\])*\")|//[^\n]*|/\*.*?\*/", lambda m: m.group(1) or "", text, flags=re.S)
v = json.loads(re.sub(r",(\s*[}\]])", r"\1", text))
for k in sys.argv[2:]: v = v.get(k, "-")
print(v)' "$@"
}
ENV=swift.swiftEnvironmentVariables

mkdir -p "$T/home" "$T/bin" "$T/skia/out/x" "$T/sdl/lib"
: >"$T/skia/out/x/libskia.a"; : >"$T/sdl/lib/libSDL3.a"
printf '#!/bin/sh\necho "$*" >>"%s/code.log"\n' "$T" >"$T/bin/code"; chmod +x "$T/bin/code"
# run <app> <platform>: the editor command as it is typed, in that folder.
run() {
  local tool=$TOOLS_REPO/Android/compose-android; [ "$2" = android ] || tool=$TOOLS_REPO/Linux/compose-linux
  (cd "$T/$1" && HOME=$T/home XDG_CACHE_HOME=$T/home/.cache SKIA_DIR=$T/skia SDL_DIR=$T/sdl PATH=$T/bin:$PATH "$tool" editor)
}
app() { mkdir -p "$T/$1"; printf 'product=App\n' >"$T/$1/compose.properties"; }

# An app that was cloned, without settings.
app cloned; run cloned android >/dev/null
S=$T/cloned/.vscode/settings.json; C=$T/cloned/.sourcekit-lsp/config.json
expect "android: the platform" android "$(value "$S" $ENV COMPOSE_PLATFORM)"
expect "android: this computer's plugin" 1 "$(value "$S" $ENV SWIFT_MULTIPLATFORM_MACROS | grep -c "^$T/home/.*/compose-android/SwiftMultiplatformMacros$")"
expect "android: sourcekit's SDK" 0 "$(has "$C" __SDK__)"
expect "android: sourcekit's triple" aarch64-unknown-linux-android28 "$(value "$C" swiftPM triple)"
expect "the extension is installed" 1 "$(has "$T/code.log" --install-extension)"
cp "$S" "$T/first"; run cloned android >/dev/null
expect "a second time changes nothing" 0 "$(cmp -s "$S" "$T/first" && echo 0 || echo 1)"

app cloned-linux; run cloned-linux linux >/dev/null
S=$T/cloned-linux/.vscode/settings.json; C=$T/cloned-linux/.sourcekit-lsp/config.json
expect "linux: the platform" linux "$(value "$S" $ENV COMPOSE_PLATFORM)"
expect "linux: Skia" "$T/skia" "$(value "$S" $ENV SKIA_DIR)"
expect "linux: SDL" "$T/sdl" "$(value "$S" $ENV SDL_DIR)"
expect "linux: no ready-made plugin" - "$(value "$S" $ENV SWIFT_MULTIPLATFORM_MACROS)"
expect "linux: no Android SDK" - "$(value "$C" swiftPM swiftSDK)"

# What a person wrote stays, and the rest is added.
app own; mkdir -p "$T/own/.vscode" "$T/own/.sourcekit-lsp"
S=$T/own/.vscode/settings.json; C=$T/own/.sourcekit-lsp/config.json
cat >"$S" <<'T'
{
  // mine, with a { brace and "quotes"
  "editor.tabSize": 3,
  "files.exclude": { "**/x": true },
  "swift.swiftEnvironmentVariables": { "COMPOSE_PLATFORM": "linux", "MINE": "//not a comment" },
}
T
printf '{ "swiftPM": {}, "logging": { "level": "debug" } }\n' >"$C"
said=$(run own android)
expect "a comment stays" 1 "$(has "$S" '// mine, with a { brace')"
expect "a setting stays" 3 "$(value "$S" editor.tabSize)"
expect "a platform that was chosen stays" linux "$(value "$S" $ENV COMPOSE_PLATFORM)"
expect "and is said" 1 "$(printf '%s\n' "$said" | grep -c "Kept your $ENV > COMPOSE_PLATFORM")"
expect "a variable stays" //not\ a\ comment "$(value "$S" $ENV MINE)"
expect "the missing variable is added" 1 "$(value "$S" $ENV SWIFT_MULTIPLATFORM_MACROS | grep -c SwiftMultiplatformMacros)"
expect "into an empty object" .build/editor "$(value "$C" swiftPM scratchPath)"
expect "beside sourcekit's own" debug "$(value "$C" logging level)"
expect "which is still JSON" 0 "$(python3 -c 'import json, sys; json.load(open(sys.argv[1]))' "$C" && echo 0 || echo 1)"

app broken; mkdir -p "$T/broken/.vscode"
printf '{ "a": 1 "b": 2 }\n' >"$T/broken/.vscode/settings.json"; cp "$T/broken/.vscode/settings.json" "$T/first"
run broken android >/dev/null
expect "a file that cannot be read is not touched" 0 "$(cmp -s "$T/broken/.vscode/settings.json" "$T/first" && echo 0 || echo 1)"

mkdir -p "$T/nowhere"; run nowhere linux >/dev/null
expect "outside an app nothing is written" 0 "$([ -e "$T/nowhere/.vscode" ] && echo 1 || echo 0)"

# A host of an ssh config given once can be picked without giving it again.
printf 'Host box other\n  User me\n' >"$T/ssh_config"
linux() { COMPOSE_SSH_CONFIG= HOME=$T/home XDG_CACHE_HOME=$T/home/.cache "$TOOLS_REPO/Linux/compose-linux" "$@"; }
linux device box --ssh-config "$T/ssh_config" >/dev/null
expect "the next pick" 0 "$(linux device other >/dev/null 2>&1 && echo 0 || echo 1)"
expect "which is kept" "$(printf '%s\tssh\tpicked' other)" "$(linux devices | grep -w other)"

# The .vsix for others: built into a folder, nothing installed and nothing of this computer in it.
"$TOOLS_REPO/pack-extension" "$T/release out" >/dev/null
V=$(ls "$T/release out"/swift-multiplatform-*.vsix)
inside() { python3 -I -c 'import sys, zipfile; print("\n".join(zipfile.ZipFile(sys.argv[1]).namelist()))' "$V"; }
expect "the manifest" 1 "$(inside | grep -cxF extension.vsixmanifest)"
expect "the program" 1 "$(inside | grep -cxF extension/extension.js)"
expect "the licence" 1 "$(inside | grep -cxF extension/LICENSE.txt)"
expect "no path of this computer" 0 "$(inside | grep -c tool.json || true)"
expect "one version in both manifests" 1 "$(grep -cF "Version=\"$(basename "$V" .vsix | sed 's/.*-//')\" Publisher" "$TOOLS_REPO/Android/vscode/extension.vsixmanifest")"

exit $failed
