# Making a Linux app

A Linux app opens a window (SDL3, Skia on OpenGL ES) on Wayland or X11. Its screens can also be drawn into pictures, to
test, measure, debug and package them without a display.

```
swift-multiplatform new ~/MyApp       one app for Android, iPhone, iPad, Mac, Apple TV, Android TV and Linux: [its folders](https://github.com/CubanAzcuy/swift-multiplatform/blob/main/docs/multiplatform/APP_FOLDERS.md)
cd ~/MyApp && swift-multiplatform linux check             what is installed, what is missing
swift-multiplatform linux test                            tests and screenshots
```

## On another computer

Linux apps are built on Linux. From a Mac, name a computer that ssh reaches without asking for a password:

```
swift-multiplatform linux devices --ssh-config ~/.ssh/config          the computers in it
swift-multiplatform linux device my-box --ssh-config ~/.ssh/config    use this one from now on
```

Every command then copies the library and the app there, runs there and brings `.build/linux-out` back. Error messages
name the files on your computer. `--device <name>` uses another one once; `--device local` is this computer.

## What the computer needs

`swift-multiplatform linux check` lists it, with the command to install what is missing. It installs nothing itself. It needs Swift
6.4.4 (swiftly), a C++ compiler, the headers of fontconfig, freetype, OpenSSL and curl, fonts, and Skia
(`Linux/get-skia.sh`, arm64 only so far). For the window: cmake, ninja, the Wayland, X11, EGL and D-Bus headers,
and SDL (`Linux/get-sdl.sh` builds the pinned release). Without SDL everything but the window builds.

## Commands

| Command | Does |
|---|---|
| `build` | optimised, with names. `--release` also makes a copy without names, `--debug` builds unoptimised |
| `test` | runs `Tests/`, draws every screen, fails when one differs from `Tests/Screenshots`; `--record` keeps them |
| `run` | builds it and opens its window; from a Mac, on the desktop of the Linux computer |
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
// platform/linux/main.swift
ComposeLinux.main(
    title: "My App",
    icon: "assets/icon.png",
    state: WindowState(size: CGSize(width: 900, height: 600)),
    screens: [("app", { App() })]
)
```

Started without arguments, the app opens its window on the first screen. The screens listed there are what `shot`, `test`,
`profile` and `debug` can draw. Put files the app reads in `assets/`
(`ComposeLinux.assets` says where they are) and fonts it brings along in `fonts/`.

## The package

`swift-multiplatform linux package` makes `<name>-linux-<arch>/` with a start script, the program (Swift's libraries are inside it),
assets, fonts and `REQUIRES.txt`. Unpack it on a system at least as new and start the script. The system provides
glibc, libstdc++, fontconfig, freetype and fonts.

## In VS Code

The app's folder has tasks named "Linux: …" under Terminal > Run Task. They use the computer picked with
`swift-multiplatform linux device`.

`swift-multiplatform linux editor` adds the VS Code extension and writes this app's editor settings for Linux; settings that are there stay. While the editor
follows Linux ("Which Platform's Files Should the Editor Follow?"), the bottom bar has the computer, Run and Debug. Debug opens lldb in a terminal: there is no
breakpoint debugging of Linux apps in VS Code's own debugger yet.

## The window

As Compose for desktop does it:

- A mouse click presses, a mouse drag selects and never scrolls, fingers scroll. Escape is Back, Tab moves the focus.
- A wheel notch scrolls √height × 3 pixels, smoothed over 100 ms at most; a touchpad moves the content at once. Shift turns
  the wheel sideways. Nothing flings after the wheel.
- Text comes from the desktop's input method, with composing text and the candidates at the caret.
- Without the focus the lifecycle is started, minimised it is created.
- What `rememberSaveable` has is written to `~/.local/state/<app>/saved-state` when the window loses the focus or closes,
  and comes back at the next start.
- The window's frame is the desktop's. Dark or light follows the desktop.
- `LinuxDesktop.shared` says which desktop it is and its accent colour, contrast, text scale, font and button side.
- `WindowState` places the window: `placement` (floating, maximised, full screen), `isMinimized`, `size` in dp.

`COMPOSE_SOFTWARE=1` draws without the GPU, `COMPOSE_FRAME_LOG=1` prints each frame's times, `COMPOSE_WINDOW_SHOT=<png>`
writes each frame into a picture, `COMPOSE_QUIT_AFTER=<frames>` closes the window.

## What doesn't exist yet

- A screen reader, drag and drop, the primary selection, file dialogs, notifications.
- Themes for GNOME, KDE Plasma, COSMIC and Cinnamon; the desktop's accent and font are read but nothing draws with them yet.
- Desktop files and icons, Flatpak or AppImage.
- A test on x86_64: its Skia is downloaded and checked, but nothing has been built with it yet.
