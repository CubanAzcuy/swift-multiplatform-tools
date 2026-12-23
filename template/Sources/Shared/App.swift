import MetalCompose
import MetalComposeRuntime

/// The app's screens. Android and Linux both show this; what only one of them needs is in Sources/Android and Sources/Linux.
@Composable
public func App() {
    let count = rememberSaveable { mutableStateOf(0) }, colors = LocalColorScheme.current
    Column(Modifier.empty.fillMaxSize().background(colors.background).safeDrawingPadding().padding(24), verticalArrangement: .spacedBy(16)) {
        BasicText("__NAME__", style: TextStyle(size: 32).copy(fontWeight: .bold, color: colors.label))
        BasicText("Swift, drawn by Compose.", style: TextStyle(size: 16).copy(color: colors.secondaryLabel))
        Box(Modifier.empty.clip(.rounded(24)).background(Color(0xFF6650A4)).clickable {
            count.value += 1
            print(tapped(count.value))
        }.padding(horizontal: 24, vertical: 14)) {
            BasicText(tapped(count.value), style: TextStyle(size: 16).copy(color: Color(0xFFFFFFFF)))
        }
    }
}

/// Logic without a screen is tested in Tests/SharedTests.
public func tapped(_ count: Int) -> String { "Tapped \(count) times" }
