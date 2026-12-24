import AppData
import FeatureHome
import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// The whole app, the same on every platform: it puts the features together.
@Composable
public func App() {
    HomeScreen(greetings: LocalGreetings())
}
