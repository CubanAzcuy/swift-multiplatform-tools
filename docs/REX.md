# In Rex

```sh
cd MyApp
swift-multiplatform rex            # or: swift-multiplatform rex linux
```

It opens a tab with the build on top and, on Android, what the running app prints below it. With several phones connected it first asks which one.
The log waits for the app and starts again with it.
A second tab has the code, if you have an editor for the terminal: the one in `EDITOR`, or else [Helix](https://helix-editor.com) or Neovim. Helix completes
Swift without setup, through the `sourcekit-lsp` that comes with Swift. An editor of our own for Rex is planned, not built.

The layout is in `rex/open.sh`; change it as you like.
