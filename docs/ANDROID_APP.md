# Making an Android app

```
Platforms/Android/compose-android check                          what is installed, what is missing
Platforms/Android/compose-android new ~/MyApp --id com.me.myapp  a new app
cd ~/MyApp && …/compose-android run                              build, install, start
```

To type less: `ln -s "$PWD/Platforms/Android/compose-android" /usr/local/bin/`.

**In VS Code:** open the app's folder and press Cmd-Shift-B to run it. Terminal > Run Task has the rest: release version, logs,
last crash, setup check. Install the Swift extension for completion; the app's folder already tells it to use the Android SDK.
The library's own folder has a task for making a new app.

| Command | Does |
|---|---|
| `build` | builds the APK and says where it is |
| `run` | builds, installs, starts; if the app stops at once, shows why |
| `logs` | what `print` and `NSLog` write (debug builds) |
| `crash` | the last crash, with Swift names and lines |
| `clean` | deletes the app's build files |

`compose-android editor` adds two buttons to VS Code's bottom bar: the phone (click it for a list) and Run. It is needed once per computer.

Without it, `compose-android device` (in VS Code: Terminal > Run Task > "Android: pick the phone") picks one from a list and
remembers it; `--device <serial>` uses another one once, `--release` makes the small version. It is signed with the debug key: set your own in
`android/app/build.gradle.kts` before publishing.

The first build on a computer also builds the `@Composable` compiler plugin, which takes a few minutes. All apps share it.
Afterwards a change is on the phone in about 15 seconds.

## What is in an app

```
Package.swift              the app is one dynamic library
Sources/MyApp/App.swift    the screens. compose_main is what Android calls
compose.properties         names for compose-android
android/                   an ordinary Gradle project; open it in Android Studio if you like
```

```swift
@_cdecl("compose_main")
public func composeMain() { ComposeApp.setContent { App() } }
```

It must be `public`, or Android doesn't find it. `ComposeActivity` shows the content full screen. To put it inside other Android
views, use `ComposeView(context)` in a layout. One `ComposeView` at a time for now.

## What it needs

Swift 6.4.4 with its Android SDK, Android Studio (for the SDK and Java) and an NDK. Phones from Android 10, 64-bit.
A Mac is what this was tried on; Linux should work the same but hasn't been tried.
