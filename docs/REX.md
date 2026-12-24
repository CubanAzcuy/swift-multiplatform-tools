# In Rex

```sh
cd MyApp
swift-multiplatform rex            # or: swift-multiplatform rex linux
```

It opens a tab with the build on top and, on Android, what the running app prints below it. With several phones connected it first asks which one.
The log waits for the app and starts again with it.
The layout is in `rex/open.sh`; change it as you like.
