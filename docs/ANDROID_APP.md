# Making an Android app

```
swift-multiplatform android check                       what is installed, what is missing
swift-multiplatform new ~/MyApp --id com.me.myapp  a new app
cd ~/MyApp && swift-multiplatform android run                              build, install, start
```

`setup` puts the command on your PATH.

**In VS Code:** open the app's folder and press Cmd-Shift-B to run it. Terminal > Run Task has the rest: release version, logs,
last crash, setup check. Install the Swift extension for completion; the app's folder already tells it to use the Android SDK.

| Command | Does |
|---|---|
| `build` | builds the APK and says where it is |
| `run` | builds, installs, starts; if the app stops at once, shows why |
| `logs` | what `print` and `NSLog` write (not in release builds) |
| `crash` | the last crash, with Swift names and lines |
| `audit` | is the app library under 20 MB, aligned for 16 KB pages, free of full Foundation; what is biggest |
| `profile` | where the running app spends its time |
| `debug` | the Swift debugger |
| `devices` | the phones; `--json` for a program |
| `clean` | deletes the app's build files |

`swift-multiplatform editor` adds three buttons to VS Code's bottom bar: the phone (click it for a list), Run and Debug.
It is needed once per computer, and again after an update of this library. Compile errors show under Problems; click one to go to the line.

Without it, `swift-multiplatform android device` (in VS Code: Terminal > Run Task > "Android: pick the phone") picks one from a list and
remembers it; `--device <serial>` uses another one once, `--release` makes the small version. It is signed with the debug key: set your own in
`android/app/build.gradle.kts` before publishing.

The first build on a computer also builds the `@Composable` compiler plugin, which takes a few minutes. All apps share it.
Afterwards a change is on the phone in about 15 seconds.

## Tests on the phone

```sh
swift-multiplatform android test                    every test in tests/screens-android
swift-multiplatform android test SearchScreenTests  one class, or Class.test
swift-multiplatform android test --record           writes the golden pictures anew
```

They are XCTest classes that draw screens with `runComposeUiTest`, and compare them with
`try t.onRoot().assertAgainstGolden("search")`. The goldens are `tests/screens-android/__goldens__/search.android.png`.
A golden that is missing is written, and its test fails once. For a screen that differs the command fails, and
`search.android.actual.png` and `search.android.diff.png` (changes in magenta) are written beside the golden.
Record and compare on the same kind of phone or emulator, as graphics and screen size change the pictures.
The tests are made at 480 dpi; `DPI=320` says another density.

`Package.swift` names them in its Android case, with what they use:

```swift
package.targets.append(
    .testTarget(
        name: "AndroidScreenTests",
        dependencies: ["FeatureSearchImpl", ui, runtime],
        path: "tests/screens-android"
    )
)
```

Another folder: `androidTests=` in `compose.properties`. Tests are found in the files themselves: XCTest's assertions and
`async` tests work, the rest of XCTest is not there. The app's assets come along, its Android resources and manifest don't.

## Speed

`build` and `run` make an app that runs at full speed: it is not debuggable, so Android compiles its Kotlin and does not
check every call into Java. After installing, `run` also has the phone compile it at once. It is profileable, so it can be
recorded. `--debug` makes a debuggable app, which is much slower. Don't judge speed with it.

## Size check

`swift-multiplatform android audit` looks at the library of the last build. It warns if `libComposeApp.so` is over 20 MB, if it is not
aligned for 16 KB pages, or if full Foundation or ICU is inside. It lists the biggest modules. `build --release` runs it too
and only speaks up when something is wrong. The usual fix for Foundation is `import FoundationEssentials` in the app and in
the packages it uses.

## Where the time goes

```
swift-multiplatform android run
swift-multiplatform android profile 10      then use the app for ten seconds
```

It prints the 25 most expensive functions of the main thread, with their own time only, and writes a full report with
flame graphs to `.build/profile/report.html`. The first time takes longer, because the phone's own libraries are copied
over. It needs python3.

## The debugger

In VS Code: press Debug in the bottom bar, or F5. Set breakpoints in Swift files before or after. It builds a debuggable
app, starts it and attaches. Stop ends the session and tidies up.

In a terminal: `swift-multiplatform android debug --break App.swift:12`. This is lldb: `bt` shows where you are, `n` steps, `c` goes on,
Ctrl-C stops a running app, `quit` leaves. Attaching is slow the first time, while lldb copies the phone's libraries.
If the session ends before the app was let go, the app is stopped, so no "waiting for debugger" box stays on the phone.
Another editor can use `debug-prep`, which prints what to attach with, as JSON.
`debug-end` tidies up if something was left behind.

**Known limit:** the `@Composable` macro rewrites a function's body, so a breakpoint on a line inside one lands on the
function's last line. Breakpoints in other functions, such as logic the screens call, land where they are put, and in the
debugger a composable's parameters can still be read.

Swift is built the same way as for `run`, so some variables are optimised away. To see more of them, build once with
`SWIFT_FLAGS="-Xswiftc -Onone" swift-multiplatform android debug`. That rebuilds everything.

## Kotlin of your own

A Swift package can bring Kotlin: a Gradle library in its folder `Android`. Apps that use the package get it by
themselves; there is nothing to add to their Gradle files.

```sh
swift-multiplatform android new-module camera     # in the package's folder; --id org.me.camera picks the namespace
```

That makes `Android/camera`, with `build.gradle.kts`, a manifest and `consumer-rules.pro`. Kotlin goes in
`Android/camera/src/main/kotlin`. A package can have `Android/build.gradle.kts`, several folders `Android/<name>`, or both.
The Gradle name is the package's folder, and `-<name>` for a module in a folder of its own: `my-package`, `my-package-camera`.
One of them uses another with `implementation(project(":${projectDir.parentFile.parentFile.name}"))` for the one in `Android`.
Every module of a package goes into every app that uses the package, also when the app uses only some of its Swift products.

`build` writes `.build/android-modules.gradle.kts`, which `platform/android/settings.gradle.kts` applies, and
`.build/android-modules-app.gradle.kts`, which `app/build.gradle.kts` applies. An app made before this has lines of its own
that read `.build/android-modules.txt`; they still work. To move such an app over, replace them with those of
[the template](../template/platform/android).

## What is in an app

```
Package.swift              one shared target, and a thin one for each platform
source/app/App.swift       the whole app: App(). Every platform shows it
platform/android/swift/    what only Android needs: compose_main, which it calls
source/core, data, feature modules; all folders: [its folders](https://github.com/CubanAzcuy/swift-multiplatform/blob/main/docs/multiplatform/APP_FOLDERS.md)
tests/core/                tests of the logic
compose.properties         names for swift-multiplatform android and swift-multiplatform linux
platform/android/          an ordinary Gradle project; open it in Android Studio if you like
```

```swift
@_cdecl("compose_main")
public func composeMain() { ComposeApp.setContent { App() } }
```

It must be `public`, or Android doesn't find it. `ComposeActivity` shows the content full screen. To put it inside other Android
views, use `ComposeView(context)` in a layout. One `ComposeView` at a time for now.

## 32-bit TVs

Many Android TVs run a 32-bit system only (`armeabi-v7a`). `run`, `test` and `debug` build for whatever the connected device
runs, so on such a TV there is nothing to do. For a release that has both, say so in `compose.properties`:

```
androidAbis=arm64-v8a,armeabi-v7a
```

`build --release` then puts one library per processor into the APK, and Gradle's `bundleRelease` run after it takes the same
ones into an AAB. Each processor is a Swift build of its own. `--abi armeabi-v7a` builds only that, once, also to try the
32-bit version on a phone that runs 32-bit apps (then `profile`, `debug` need the same `--abi`).

## What it needs

Swift 6.4.4 with its Android SDK, Android Studio (for the SDK and Java) and an NDK. Phones and televisions from Android 9, 64-bit or 32-bit (see [32-bit TVs](#32-bit-tvs)).
A Mac is what this was tried on; Linux should work the same but hasn't been tried.
