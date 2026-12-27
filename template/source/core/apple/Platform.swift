#if os(tvOS)
let platformName = "Apple TV"
#elseif targetEnvironment(macCatalyst) || os(macOS)
let platformName = "Mac"
#else
let platformName = "iPhone and iPad"
#endif

/// How much larger the screens are drawn than on a phone: an Apple TV has 1920 points across and is seen from the sofa.
#if os(tvOS)
public let screenScale = 2.0
#else
public let screenScale = 1.0
#endif
