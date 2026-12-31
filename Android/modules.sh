# The Kotlin that Swift packages bring, as Gradle modules. Sourced by compose-android, after compose-common.sh.

# The packages with a folder Android, spelled so: a Mac's disk would take an app's own Gradle folder, android, for it.
packages_with_android() { local dir; packages | while IFS= read -r dir; do ! ls "$dir" | grep -qx Android || printf '%s\n' "$dir"; done; }
# One a line: the Gradle name, a tab, the folder. A package has a module in Android, in folders Android/<name>, or both.
package_modules() {
  local dir file folder name
  packages_with_android | while IFS= read -r dir; do
    for file in "$dir/Android/build.gradle.kts" "$dir"/Android/*/build.gradle.kts; do
      [ -f "$file" ] || continue
      folder=${file%/build.gradle.kts}; name=$(basename "$dir")
      [ "$folder" = "$dir/Android" ] || name=$name-$(basename "$folder")
      printf '%s\t%s\n' "$name" "$folder"
    done
  done
}
# For the inside of a Kotlin string.
kotlin_text() { local s=${1//\\/\\\\}; s=${s//\"/\\\"}; s=${s//\$/\\\$}; printf '%s' "$s"; }
# Writes what the app's Gradle files read, so an app has only what it uses:
#   android-modules.gradle.kts      for settings.gradle.kts: includes the modules
#   android-modules-app.gradle.kts  for app/build.gradle.kts: the app depends on them
#   android-modules.txt             for apps that do both with lines of their own
gradle_modules() {
  local out=$PACKAGE/.build/android-modules name folder taken
  mkdir -p "$PACKAGE/.build"
  package_modules >"$out.txt"
  taken=$({ echo app; cut -f1 "$out.txt"; } | sort | uniq -d)
  [ -z "$taken" ] || die "Two Gradle modules would be called $taken (app is the app itself). Rename a package's folder, or a folder in its Android."
  {
    echo "// Written by compose-android at every build. settings.gradle.kts applies it."
    while IFS=$'\t' read -r name folder; do
      name=$(kotlin_text "$name")
      # An app with lines of its own may have included it already.
      printf 'if (findProject(":%s") == null) include(":%s")\n' "$name" "$name"
      printf 'project(":%s").projectDir = file("%s")\n' "$name" "$(kotlin_text "$folder")"
    done <"$out.txt"
  } >"$out.gradle.kts"
  {
    echo "// Written by compose-android at every build. app/build.gradle.kts applies it."
    echo "dependencies {"
    while IFS=$'\t' read -r name folder; do printf '    "implementation"(project(":%s"))\n' "$(kotlin_text "$name")"; done <"$out.txt"
    echo "}"
  } >"$out-app.gradle.kts"
}
# A new Gradle module of the package here or above: Android/$TARGET, with its build file, manifest and rules for R8.
# Its namespace: $ID, or one under that of the package's Android module or the app's id.
new_module() {
  [ -n "$TARGET" ] || die "Which? swift-multiplatform android new-module camera"
  [[ $TARGET =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ ]] || die "Use lowercase letters, digits and -, such as camera"
  case $TARGET in src|build) die "Android/$TARGET is Gradle's. Pick another name." ;; esac
  local dir=$PWD base= namespace module
  while [ ! -f "$dir/Package.swift" ]; do [ "$dir" != / ] || die "No Swift package here or above: no Package.swift."; dir=$(dirname "$dir"); done
  # A Mac's disk would put it in an app's own Gradle folder, android.
  ! ls "$dir" | grep -ix android | grep -qvx Android || die "$dir has a folder android already, spelled so. Modules go in Android: make them in a package of their own."
  module=$dir/Android/$TARGET
  [ ! -e "$module" ] || die "$module exists already."
  namespace=$ID
  if [ -z "$namespace" ]; then
    [ ! -f "$dir/Android/build.gradle.kts" ] || base=$(sed -n 's/^ *namespace *= *"\([^"]*\)".*/\1/p' "$dir/Android/build.gradle.kts" | head -1)
    [ -n "$base" ] || [ ! -f "$dir/compose.properties" ] || base=$(sed -n 's/^id=//p' "$dir/compose.properties" | head -1)
    [ -n "$base" ] || base=com.example.$(basename "$dir" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9')
    namespace=$base.$(printf %s "$TARGET" | tr -d -)
  fi
  [[ $namespace =~ ^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$ ]] || die "$namespace is not a valid namespace. Give one with --id com.example.camera"
  mkdir -p "$module/src/main"
  cat >"$module/build.gradle.kts" <<T
plugins { id("com.android.library") }

android {
    namespace = "$namespace"
    compileSdk = 37
    defaultConfig { minSdk = 28; consumerProguardFiles("consumer-rules.pro") }
}

// For what Android/build.gradle.kts of this package holds:
// dependencies { implementation(project(":\${projectDir.parentFile.parentFile.name}")) }
T
  cat >"$module/src/main/AndroidManifest.xml" <<T
<!-- The permissions and components this module needs. Every app that uses the package gets them. -->
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
</manifest>
T
  printf '# Swift calls these by name.\n-keep class %s.** { *; }\n' "$namespace" >"$module/consumer-rules.pro"
  say "Made $module"; echo "  Kotlin goes in $module/src/main/kotlin"
}
