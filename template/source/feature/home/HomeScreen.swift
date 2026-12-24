import AppData
import Core
import SwiftMultiplatform
import SwiftMultiplatformRuntime

@Composable
public func HomeScreen(greetings: GreetingRepository) {
    let count = rememberSaveable { mutableStateOf(0) }, colors = LocalColorScheme.current
    Column(Modifier.empty.fillMaxSize().background(colors.background).safeDrawingPadding().padding(24), verticalArrangement: .spacedBy(16)) {
        BasicText("__NAME__", style: TextStyle(size: 32).copy(fontWeight: .bold, color: colors.label))
        BasicText(greetings.greeting(), style: TextStyle(size: 16).copy(color: colors.secondaryLabel))
        Box(Modifier.empty.clip(.rounded(24)).background(Color(0xFF6650A4)).clickable {
            count.value += 1
            print(tapped(count.value))
        }.padding(horizontal: 24, vertical: 14)) {
            BasicText(tapped(count.value), style: TextStyle(size: 16).copy(color: Color(0xFFFFFFFF)))
        }
    }
}
