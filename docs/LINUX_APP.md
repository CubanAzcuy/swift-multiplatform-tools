# Making a Linux app

There is no window yet. A Linux app builds, its screens are drawn with Skia into pictures, and it can be tested, measured,
debugged and packaged. That is all so far.

```
Platforms/Linux/compose-linux new ~/MyApp       the same app as compose-android new: shared screens, two thin parts
cd ~/MyApp && …/compose-linux check             what is installed, what is missing
…/compose-linux test                            tests and screenshots
```

## On another computer

Linux apps are built on Linux. From a Mac, name a computer that ssh reaches without asking for a password:

```
compose-linux devices --ssh-config ~/.ssh/config          the computers in it
compose-linux device my-box --ssh-config ~/.ssh/config    use this one from now on
```

Every command then copies the library and the app there, runs there and brings `.build/linux-out` back. Error messages
name the files on your computer. `--device <name>` uses another one once; `--device local` is this computer.

## What the computer needs

`compose-linux check` lists it, with the command to install what is missing. It installs nothing itself. It needs Swift
6.4.4 (swiftly), a C++ compiler, the headers of fontconfig, freetype, OpenSSL and curl, fonts, and Skia
(`Platforms/Linux/get-skia.sh`, arm64 only so far).

## Commands

| Command | Does |
|---|---|
| `build` | optimised, with names. `--release` also makes a copy without names, `--debug` builds unoptimised |
| `test` | runs `Tests/`, draws every screen, fails when one differs from `Tests/Screenshots`; `--record` keeps them |
| `run` | builds and starts it: it draws its first screen |
| `shot [screen…]` | screenshots in `.build/linux-out/shots`; `--size 393x852@2` is width x height @ density |
| `audit` | size, shared libraries, whether full Foundation is in, the biggest modules |
| `profile [seconds] [screen]` | composes and draws a screen again and again under perf; names the busiest functions |
| `debug [screen]` | a debug build in lldb; `--break App.swift:12`, then `run` |
| `package` | a folder and a `.tar.gz` that run without Swift |
| `clean` | deletes the app's Linux build files |

The first build takes long (about a quarter of an hour on four cores): it compiles the library and swift-syntax.

**Known limit of `debug`:** the `@Composable` macro rewrites a function's body, so a breakpoint on a line inside one
lands on the function's last line. Breakpoints in other functions land where they are put.

perf needs the system's permission: `sudo sysctl kernel.perf_event_paranoid=1`.

## In the app

```swift
// Sources/Linux/main.swift
ComposeLinux.main(screens: [("app", { App() })])
```

The screens listed there are what `shot`, `test`, `profile` and `debug` can draw. Put files the app reads in `assets/`
(`ComposeLinux.assets` says where they are) and fonts it brings along in `fonts/`.

## The package

`compose-linux package` makes `<name>-linux-<arch>/` with a start script, the program (Swift's libraries are inside it),
assets, fonts and `REQUIRES.txt`. Unpack it on a system at least as new and start the script. The system provides
glibc, libstdc++, fontconfig, freetype and fonts.

## In VS Code

The app's folder has tasks named "Linux: …" under Terminal > Run Task. They use the computer picked with
`compose-linux device`. There is no breakpoint debugging of Linux apps in VS Code yet.

## What doesn't exist yet

- A window: nothing shows on a screen.
- Input: no mouse, touch, keyboard or text input; no clipboard, no screen reader.
- Desktop integration: no portals, desktop files, icons or settings. No Flatpak or AppImage.
- x86_64: Skia's checksum is only there for arm64.
