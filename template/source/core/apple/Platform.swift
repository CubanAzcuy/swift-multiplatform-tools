#if os(tvOS)
let platformName = "Apple TV"
#elseif targetEnvironment(macCatalyst) || os(macOS)
let platformName = "Mac"
#else
let platformName = "iPhone and iPad"
#endif
