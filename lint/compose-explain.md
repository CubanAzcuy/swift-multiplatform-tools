## UnrememberedMutableState
State made in a composable without `remember` starts over on every recomposition.
    before: let count = mutableStateOf(0)
    after:  let count = remember { mutableStateOf(0) }

## CoroutineCreationDuringComposition
A `Task` in the body starts again on every recomposition, and nothing cancels it.
    before: Task { await model.load() }
    after:  LaunchedEffect(model.id) { _ in await model.load() }
            // from a tap: let scope = rememberCoroutineScope(), then scope.launch in the callback

## SuspendInComposition
Composition can't suspend.
    before: let user = await repository.user(id)
    after:  let user = remember(id) { mutableStateOf(User?.none) }
            LaunchedEffect(id) { _ in user.value = await repository.user(id) }

## LaunchedEffectConstantKey
The effect never starts again, also when what it reads changes.
    before: LaunchedEffect(true) { _ in await load(id) }
    after:  LaunchedEffect(id) { _ in await load(id) }

## ComposableNaming
A composable that emits UI is named like a type; one that returns a value like a function.
    before: @Composable func header() { Text("Hi") }
    after:  @Composable func Header() { Text("Hi") }

## ModifierParameter
A default other than `.empty` is lost as soon as a caller passes a modifier of their own.
    before: func Card(modifier: Modifier = .empty.padding(8)) { Box(modifier) {} }
    after:  func Card(modifier: Modifier = .empty) { Box(modifier.padding(8)) {} }

## ModifierWithoutDefault
Every caller has to pass one.
    before: func Card(modifier: Modifier)
    after:  func Card(modifier: Modifier = .empty)

## ModifierNaming
Callers look for `modifier`, or `xModifier` for a second one.
    before: func Card(style: Modifier = .empty)
    after:  func Card(modifier: Modifier = .empty)

## ParameterOrder
Required parameters, then the modifier, then optional ones, then trailing closures.
    before: func Card(modifier: Modifier = .empty, title: String)
    after:  func Card(title: String, modifier: Modifier = .empty)

## ModifierMissing
A public composable that emits UI without a modifier can't be placed or sized by its caller.
    before: public func Badge(text: String) { Text(text) }
    after:  public func Badge(text: String, modifier: Modifier = .empty) { Text(text, modifier: modifier) }

## ModifierNotUsedAtRoot
Size and position given by the caller then apply to a part, not the whole.
    before: Column { Text(title, modifier: modifier) }
    after:  Column(modifier) { Text(title) }

## ModifierReused
One caller's padding or size applies to each element.
    before: Text(a, modifier: modifier); Text(b, modifier: modifier)
    after:  Column(modifier) { Text(a); Text(b) }

## MultipleContentEmitters
How several top-level elements are laid out depends on the caller.
    before: func Titles() { Text(a); Text(b) }
    after:  func Titles(modifier: Modifier = .empty) { Column(modifier) { Text(a); Text(b) } }

## ContentEmitterReturningValues
Do one of the two, so that a caller knows where it draws.
    before: func Field() -> String { TextField(...); return text.value }
    after:  func Field(value: String, onChange: @escaping (String) -> Void) { TextField(...) }

## MutableParams
A change to it does not recompose.
    before: func Rows(items: NSMutableArray)
    after:  func Rows(items: [Item])

## PreviewPublic
Previews are for tools, not for callers.
    before: @Preview @Composable public func CardPreview()
    after:  @Preview @Composable func CardPreview()

## FrequentlyChangedStateReadInComposition
Read in the body, it recomposes on every scroll frame.
    before: if list.firstVisibleItemIndex > 0 { Button(...) }
    after:  let show = remember { computedStateOf { list.firstVisibleItemIndex > 0 } }
            if show.value { Button(...) }

## MissingKeyInLoop
When items move or go, their state passes to the neighbours.
    before: for item in items { Row(item) }
    after:  for item in items { key(item.id) { Row(item) } }

## CompositionLocalAllowlist
A new CompositionLocal is a dependency nobody sees in the parameters. Pass the value as a parameter, or add the name to
`--allow-locals` when it really belongs to the whole tree.
