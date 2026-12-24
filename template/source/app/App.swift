import AppData
import FeatureHome
import MetalCompose
import MetalComposeRuntime

/// The whole app, the same on every platform: it puts the features together.
@Composable
public func App() {
    HomeScreen(greetings: LocalGreetings())
}
