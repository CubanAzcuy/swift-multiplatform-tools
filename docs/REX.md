# In Rex

```sh
brew install micro yazi            # the editor and the file list, once
cd MyApp
swift-multiplatform rex            # or: swift-multiplatform rex linux
```

It opens the app in one tab, like a small editor of its own. With several phones connected it first asks which one.

```
┌─────────┬────────────────────────────┐
│ files   │ code                       │
│         │                            │
├─────────┴┬─────────────┬─────────────┤
│ build    │ tests       │ app's log   │
└──────────┴─────────────┴─────────────┘
```

| Pane | |
| --- | --- |
| files | [Yazi](https://yazi-rs.github.io). Click a file, or Enter, and it opens in the code pane |
| code | [Micro](https://micro-editor.github.io): the mouse works, Ctrl-S saves, Ctrl-Z undoes, Ctrl-F finds, Ctrl-Q closes the file |
| build | Builds, installs and starts the app. Enter does it again |
| tests | Enter runs `swift-multiplatform test`: on this computer, without a phone |
| log | Android only: what the app prints, also after it starts again |

The build does not start by itself when you save, and Micro does not complete Swift; VS Code does. The layout is in `rex/open.sh`; change it as you like.
