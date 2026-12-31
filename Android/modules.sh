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
