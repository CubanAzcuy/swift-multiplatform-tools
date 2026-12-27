import AppData
import Core
import SwiftMultiplatform
import SwiftMultiplatformRuntime

@Composable
public func HomeScreen(greetings: GreetingRepository) {
    let count = rememberSaveable { mutableStateOf(0) }, colors = LocalColorScheme.current
    // Once: this body runs again on every tap, and a repository may read a file or a database.
    let greeting = remember { greetings.greeting() }
    // Which button the remote or the keyboard is on.
    let button = remember { MutableInteractionSource() }, focused = button.collectIsFocusedAsState().value
    let unit = CGFloat(screenScale), shape = Shape.rounded(24 * unit)
    Column(Modifier.empty.fillMaxSize().background(colors.background).safeDrawingPadding().padding(24 * unit), verticalArrangement: .spacedBy(16 * unit)) {
        BasicText("__NAME__", style: TextStyle(size: 32 * unit).copy(fontWeight: .bold, color: colors.label))
        BasicText(greeting, style: TextStyle(size: 16 * unit).copy(color: colors.secondaryLabel))
        Box(Modifier.empty.clip(shape).background(Color(focused ? 0xFF8E75D0 : 0xFF6650A4)).border(3 * unit, focused ? colors.label : Color(0, 0, 0, 0), shape: shape)
            .clickable(interactionSource: button, indication: LocalIndication.current, role: .button) {
                count.value += 1
                print(tapped(count.value))
            }.padding(horizontal: 24 * unit, vertical: 14 * unit)) {
            BasicText(tapped(count.value), style: TextStyle(size: 16 * unit).copy(color: Color(0xFFFFFFFF)))
        }
    }
}
