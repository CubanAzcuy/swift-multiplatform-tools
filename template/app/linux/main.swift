import MetalCompose
import SharedApp

// The window opens on the first screen; the tools draw all of them into pictures.
ComposeLinux.main(screens: [("app", { App() })])
