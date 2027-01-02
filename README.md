# Swift Multiplatform Tools

[![License: Apache 2.0](https://img.shields.io/badge/license-Apache_2.0-blue)](LICENSE)
![State: experimental](https://img.shields.io/badge/state-experimental-orange)

Everything to start an app with [Swift Multiplatform](https://github.com/CubanAzcuy/swift-multiplatform): one command that makes, builds, runs and debugs it, and
buttons for VS Code.

> [!WARNING]
> **Vibe coded and highly experimental.** Almost all of this code was written by AI, directed by one person. It is not ready for real products:
> expect bugs, missing parts and changes that break your code without notice.

## Set up a computer

You need a Mac (or Linux, for Linux apps), git, and [swiftly](https://swift.org/install). For Android also [Android Studio](https://developer.android.com/studio) with an NDK, for
iPhone and Mac [Xcode](https://apps.apple.com/app/xcode/id497799835).

```sh
git clone https://github.com/CubanAzcuy/swift-multiplatform-tools.git
swift-multiplatform-tools/setup
```

`setup` installs Swift 6.4.4 and Swift's Android SDK, puts the command on your PATH and adds the VS Code extension. It asks before each step, says what is missing
and how to get it, and can be run again at any time.

While the repos are private, git has to be logged in: `gh auth login`, then `gh auth setup-git`.

## Your own app

```sh
swift-multiplatform new MyApp --name "My App" --id com.example.myapp
cd MyApp
swift-multiplatform android run      # on the phone, Android TV or emulator that is connected
swift-multiplatform ios              # opens the Xcode project, for iPhone, iPad, Mac and Apple TV
swift-multiplatform linux run        # on Linux, or from a Mac on a Linux computer over ssh
```

The app is a Swift package. All screens are in `source/`, shared by every platform; `platform/` has each platform's own project. The first build takes some minutes, later
ones seconds.

An app that has `tools/swift/screen-fallback/refresh` gets it run before each Android, Apple and Linux build made by this command (not by
Xcode itself). `SMP_NO_FALLBACK_REFRESH=1` turns that off.

| Command | Does |
|---|---|
| `new <folder>` | Makes an app |
| `module feature/search` | Adds a module to it |
| `android run`, `build`, `test`, `debug`, `logs`, `crash`, `profile`, `audit` | [Android](docs/ANDROID_APP.md) |
| `linux run`, `build`, `test`, `shot`, `package`, `debug` | [Linux](docs/LINUX_APP.md) |
| `ios` | Opens the Xcode project |
| `android new-module camera` | In a package: a Gradle module for its [Kotlin](docs/ANDROID_APP.md#kotlin-of-your-own) |
| `check` | What this computer has and lacks |
| `editor` | Adds the VS Code extension and, in an app, the editor's settings it lacks (on Linux: `linux editor`) |
| `device` | Picks where the app runs: an Android phone, an iPhone, iPad or Apple TV simulator, this Mac or a Linux computer |
| `run`, `logs` | Builds and starts the app there; shows what it prints |
| `test` | Runs the app's tests on this computer, without a phone |
| `rex` | Opens the app in [Rex](docs/REX.md): files, code, build, tests and log on one screen |

## VS Code

Open the app's folder and press Cmd-Shift-B to run it on Android. The bottom bar has the phone, Run and Debug; new projects are under File > New File. The
rest is under Terminal > Run Task.

In an app you cloned, `swift-multiplatform editor` (for Linux: `swift-multiplatform linux editor`) writes `.vscode/settings.json` and `.sourcekit-lsp/config.json`.
Settings that are there stay; only missing ones are added. `./pack-extension` packs the extension as a `.vsix` in `release/`, to give to somebody without these
tools; it publishes nothing. Its buttons and new projects still need the `swift-multiplatform` command.

## Add a library

| Package | What it is |
|---|---|
| [swift-multiplatform-navigation](https://github.com/CubanAzcuy/swift-multiplatform-navigation) | Pages and going back |
| [swift-multiplatform-http](https://github.com/CubanAzcuy/swift-multiplatform-http) | HTTP |
| [swift-multiplatform-storage](https://github.com/CubanAzcuy/swift-multiplatform-storage) | Settings, secrets, encrypted files |
| [grdb-sq](https://github.com/CubanAzcuy/grdb-sq) | `.sq` files for GRDB: SQL in, typed Swift out |
| [swift-multiplatform-platform](https://github.com/CubanAzcuy/swift-multiplatform-platform) | Permissions, camera, pickers, sharing |
| [swift-multiplatform-player](https://github.com/CubanAzcuy/swift-multiplatform-player), [-video](https://github.com/CubanAzcuy/swift-multiplatform-video) | Video |
| [tile](https://github.com/CubanAzcuy/tile) | Images from the network |

In the app's `Package.swift`, add `library("swift-multiplatform-http")` to `dependencies`, and the product to the module that uses it:

```swift
.product(name: "SwiftMultiplatformHttp", package: "swift-multiplatform-http")
```

What a library needs on Android comes along by itself.

**Foundation** is big on Android, Linux and the web (on Android it brings 36 MB of data). The build looks whether anything in the app imports it there:
if something does, the libraries use it too, and if nothing does they use a small replacement. There is nothing to set; the build says which it took and why.

**Video** needs newer Apple systems than a new app asks for. In `Package.swift` write `platforms: [.iOS("17.4"), .tvOS("17.4"), .macOS("14.4")]`, and in Xcode set the
minimum of iOS and tvOS to 17.4. On Linux it also needs `apt install libmpv-dev`.

## Tests

```sh
tests/android-modules-test.sh    # Kotlin modules of packages; needs no SDK and no phone
tests/editor-test.sh             # the editor commands and settings; needs python3, no VS Code
```

## Checks for all our repositories

`lint/` holds the lint and format settings of every repository, the check that runs them, and the Compose UI skill. In any repository
cloned beside this one:

```sh
../swift-multiplatform-tools/lint/check.sh          # SwiftLint, Compose lint, format of changed files, headers, secrets
../swift-multiplatform-tools/lint/check.sh fix      # format and correct the changed files (fix --all: every file)
../swift-multiplatform-tools/lint/check.sh explain  # each Compose finding with why and how to fix it
../swift-multiplatform-tools/lint/check.sh --sync   # copy the shared files there again, after changing them here
```

`fix` also puts each `.call()` of a chain of two or more on its own line and gives a composable's `modifier` its `= .empty`
default (`lint/fix.swift`). Compose lint errors that were there when a rule arrived are listed in the repo's
`.composelint-baseline`; remove a line when you fix it, and add none.

CI runs the same through the `lint` input of `.github/workflows/library-checks.yml`. Here it is `lint/check.sh`.

## License

[Apache License 2.0](LICENSE).

`Android/icu` holds data of [ICU](Android/icu/LICENSE).

Want to help? See [Contributing](CONTRIBUTING.md).
