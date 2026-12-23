#if os(Linux)
import MetalCompose
import Shared

// The screens compose-linux can draw. There is no window yet.
ComposeLinux.main(screens: [("app", { App() })])
#endif
