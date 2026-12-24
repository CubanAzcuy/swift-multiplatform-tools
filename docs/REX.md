# In Rex

```sh
brew install micro yazi            # the editor and the file list, once
cd MyApp
swift-multiplatform rex            # or with a device: swift-multiplatform rex "iPad Air"
```

It opens the app in one tab, like a small editor of its own. The first time it asks where the app should run: an Android phone, an iPhone or iPad
simulator, this Mac, or a Linux computer. `swift-multiplatform device` changes it at any time, and the build and the log follow.

```
┌─────────┬──────────────────┬─────────┐
│ files   │ code             │ tests   │
│         │                  │         │
│         ├──────────────┬───┴─────────┤
│         │ app's log    │ build       │
└─────────┴──────────────┴─────────────┘
```

| Pane | |
| --- | --- |
| files | [Yazi](https://yazi-rs.github.io). Click a file, or Enter, and it opens in the code pane |
| code | [Micro](https://micro-editor.github.io): the mouse works, Ctrl-S saves, Ctrl-Z undoes, Ctrl-F finds, Ctrl-Q closes the file |
| build | Builds, installs and starts the app. Enter does it again; `d` and Enter picks another device first |
| tests | Enter runs `swift-multiplatform test`: on this computer, without a phone |
| log | What the app prints, also after it starts again or on another device. On Linux that is in the build pane |

The build does not start by itself when you save, and Micro does not complete Swift; VS Code does. The layout is in `rex/open.sh`; change it as you like.
